//! A network disconnect must not leave a truncated file under a trusted
//! name, and a late collision must never overwrite another transfer.
use std::fs::{self, File, OpenOptions};
use std::io;
use std::path::{Path, PathBuf};

pub(super) struct StagedUpload {
    temporary: PathBuf,
    destination: PathBuf,
}

fn new_file(path: &Path) -> io::Result<File> {
    let mut options = OpenOptions::new();
    options.create_new(true).write(true);
    #[cfg(unix)]
    {
        use std::os::unix::fs::OpenOptionsExt;
        options.mode(0o600);
    }
    options.open(path)
}

impl StagedUpload {
    pub(super) fn create(destination: PathBuf) -> io::Result<(Self, File)> {
        let temporary =
            destination.with_file_name(format!(".localsend-{}.part", uuid::Uuid::new_v4()));
        let file = new_file(&temporary)?;
        Ok((
            Self {
                temporary,
                destination,
            },
            file,
        ))
    }

    /// Called only after byte count, flush and optional checksum succeeded.
    /// Unlike rename, hard_link never replaces an existing destination.
    pub(super) fn publish(self) -> io::Result<()> {
        match fs::hard_link(&self.temporary, &self.destination) {
            Ok(()) => Ok(()),
            Err(e) if e.kind() == io::ErrorKind::AlreadyExists => Err(e),
            // Android shared storage and FAT volumes may not support links.
            // Copy only verified bytes, exclusively creating the destination.
            Err(_) => self.copy_exclusive(),
        }
    }

    fn copy_exclusive(&self) -> io::Result<()> {
        let mut source = File::open(&self.temporary)?;
        let metadata = source.metadata()?;
        let mut output = new_file(&self.destination)?;
        let result = io::copy(&mut source, &mut output).and_then(|written| {
            if written != metadata.len() {
                return Err(io::Error::from(io::ErrorKind::UnexpectedEof));
            }
            if let Ok(modified) = metadata.modified() {
                let _ = output.set_modified(modified);
            }
            Ok(())
        });
        if result.is_err() {
            drop(output);
            let _ = fs::remove_file(&self.destination);
        }
        result
    }
}

impl Drop for StagedUpload {
    fn drop(&mut self) {
        // Only our random, exclusively created staging path is removed on
        // cancellation, including when the HTTP future itself is dropped.
        if fs::remove_file(&self.temporary).is_err() {
            tracing::warn!("Could not remove temporary receive file");
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Write;

    #[test]
    fn cancellation_and_late_collisions_preserve_existing_content() {
        let dir = std::env::temp_dir().join(uuid::Uuid::new_v4().to_string());
        fs::create_dir(&dir).unwrap();
        let path = dir.join("sample.bin");
        let (upload, file) = StagedUpload::create(path.clone()).unwrap();
        drop(file);
        drop(upload);
        assert_eq!(fs::read_dir(&dir).unwrap().count(), 0);

        let (upload, mut file) = StagedUpload::create(path.clone()).unwrap();
        file.write_all(b"new").unwrap();
        drop(file);
        fs::write(&path, b"existing").unwrap();
        assert!(upload.copy_exclusive().is_err());
        assert!(upload.publish().is_err());
        assert_eq!(fs::read(&path).unwrap(), b"existing");
        assert_eq!(fs::read_dir(&dir).unwrap().count(), 1);
        fs::remove_dir_all(dir).unwrap();
    }
}
