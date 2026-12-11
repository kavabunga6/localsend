import 'dart:async';

import 'package:localsend_app/pages/progress_page.dart';
import 'package:localsend_app/pages/receive_page.dart';
import 'package:localsend_app/provider/network/server/server_provider.dart';
import 'package:localsend_app/provider/network/server/server_utils.dart';
import 'package:localsend_app/provider/selection/selected_receiving_files_provider.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/dto/file_dto.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:routerino/routerino.dart';

/// Bind the confirmation page to the offer that created it. Never reuse
/// buttons from an old route to act on a different peer's offer.
void showReceiveRequest(ServerUtils server, String sessionId, List<FileDto> files, String? message) {
  final receiveProvider = ViewProvider((ref) {
    // No select: comparing the selected session runs the dart_mappable deep equality
    // over the whole files map on every state change.
    final session = ref.watch(serverProvider)?.session;
    final active = session?.sessionId == sessionId ? session : null;
    return ReceivePageVm(
      status: active?.status,
      sender: active?.sender ?? Device.empty,
      // An anonymous sender (empty fingerprint) has nothing to verify.
      showSenderInfo: active != null && active.sender.fingerprint.isNotEmpty,
      files: active?.files.values.map((f) => f.file).toList() ?? [],
      message: active == null ? null : message,
      onAccept: () async {
        if (ref.read(serverProvider)?.session?.sessionId != sessionId) return;
        if (message != null) {
          // accept nothing
          await ref.notifier(serverProvider).acceptFileRequest({});
          return;
        }

        final selectedFiles = ref.read(selectedReceivingFilesProvider);

        // Show progress before handing off file writes to the server isolate.
        unawaited(
          Routerino.context.pushAndRemoveUntilImmediately(
            removeUntil: ReceivePage,
            builder: () => ProgressPage(
              showAppBar: false,
              closeSessionOnClose: true,
              sessionId: sessionId,
            ),
          ),
        );

        await ref.notifier(serverProvider).acceptFileRequest(selectedFiles);
      },
      onDecline: () {
        if (ref.read(serverProvider)?.session?.sessionId == sessionId) ref.notifier(serverProvider).declineFileRequest();
      },
      onClose: () {
        if (ref.read(serverProvider)?.session?.sessionId == sessionId) ref.notifier(serverProvider).closeSession();
      },
    );
  });

  server.ref.notifier(selectedReceivingFilesProvider).setFiles(files);

  // ignore: unawaited_futures
  Routerino.context.push(() => ReceivePage(receiveProvider));
}
