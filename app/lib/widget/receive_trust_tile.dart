import 'package:flutter/material.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/receive_strings.dart';
import 'package:localsend_app/util/ui/snackbar.dart';
import 'package:refena_flutter/refena_flutter.dart';

class ReceiveTrustTile extends StatefulWidget {
  const ReceiveTrustTile();

  @override
  State<ReceiveTrustTile> createState() => _ReceiveTrustTileState();
}

class _ReceiveTrustTileState extends State<ReceiveTrustTile> {
  @override
  Widget build(BuildContext context) {
    final store = context.read(persistenceProvider);
    final strings = ReceiveStrings(context);
    final count = store.verifiedSenders.length;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      title: Text('${strings.trusted}: $count', style: Theme.of(context).textTheme.bodyMedium),
      subtitle: count == 0 ? Text(strings.pairing, style: Theme.of(context).textTheme.bodySmall) : null,
      trailing: count == 0
          ? null
          : IconButton(
              tooltip: strings.forget,
              icon: const Icon(Icons.link_off),
              onPressed: () async {
                final ok = await store.clearVerifiedSenders();
                if (!context.mounted) return;
                if (!ok) context.showSnackBar(strings.failed);
                setState(() {});
              },
            ),
    );
  }
}
