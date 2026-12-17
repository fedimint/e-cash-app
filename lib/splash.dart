import 'dart:io';

import 'package:ecashapp/app.dart';
import 'package:ecashapp/extensions/build_context_l10n.dart';
import 'package:ecashapp/lib.dart';
import 'package:ecashapp/pin_gated_app.dart';
import 'package:ecashapp/seed_input.dart';
import 'package:ecashapp/utils.dart';
import 'package:flutter/material.dart';
import 'create_wallet.dart';

class Splash extends StatefulWidget {
  final Directory dir;
  const Splash({super.key, required this.dir});

  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> {
  Object? _loadError;
  bool _recovering = false;

  @override
  void initState() {
    super.initState();
    _checkWalletStatus();
  }

  Future<void> _checkWalletStatus() async {
    final walletDir = Directory('${widget.dir.path}/client.db');
    final exists = await walletDir.exists();
    AppLogger.instance.info("Wallet exists: $exists");

    if (!mounted) return;
    final Widget screen;
    if (exists) {
      try {
        await loadMultimint(
          path: widget.dir.path,
          isDesktop: Platform.isLinux | Platform.isMacOS,
        );
      } catch (e, st) {
        AppLogger.instance.error("Error loading wallet: $e\n$st");
        if (!mounted) return;
        setState(() => _loadError = e);
        return;
      }
      final initialFeds = await federations();
      final pinRequired = await hasPinCode();
      screen = PinGatedApp(
        pinRequired: pinRequired,
        child: MyApp(
          initialFederations: initialFeds,
          recoverFederationInviteCodes: false,
        ),
      );
    } else {
      screen = CreateWallet(dir: widget.dir);
    }

    if (!mounted) return;
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => screen));
  }

  Future<void> _openRecovery() async {
    setState(() => _recovering = true);
    try {
      final words = await wordList();
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder:
              (_) => SeedPhraseInput(
                onConfirm: _handleRecoverWallet,
                validWords: words,
              ),
        ),
      );
    } catch (e, st) {
      AppLogger.instance.error("Error opening recovery: $e\n$st");
    } finally {
      if (mounted) setState(() => _recovering = false);
    }
  }

  Future<void> _handleRecoverWallet(List<String> words) async {
    try {
      await createMultimintFromWords(
        path: widget.dir.path,
        words: words,
        isDesktop: Platform.isLinux | Platform.isMacOS,
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder:
              (_) => const PinGatedApp(
                pinRequired: false,
                child: MyApp(
                  initialFederations: [],
                  recoverFederationInviteCodes: true,
                ),
              ),
        ),
        (route) => false,
      );
    } catch (e, st) {
      AppLogger.instance.error("Error restoring wallet: $e\n$st");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final loadError = _loadError;
    if (loadError != null) {
      final theme = Theme.of(context);
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.l10n.couldNotOpenWallet,
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Text(
                  '$loadError',
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                // A stored seed is never replaced, so recovery can only
                // succeed when the database has no seed at all.
                if ('$loadError'.contains('no wallet seed is stored')) ...[
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _recovering ? null : _openRecovery,
                    child: Text(context.l10n.recoverWallet),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return const Scaffold(
      body: Center(
        child: Image(
          image: AssetImage('assets/images/ecash-app.png'),
          width: 200,
        ),
      ),
    );
  }
}
