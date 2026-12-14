import 'package:flutter/material.dart';

import 'core/app_info.dart';
import 'data/profile_store.dart';
import 'ui/library_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(DualCardApp(store: SharedPreferencesProfileStore()));
}

/// 앱 루트. 명함 묶음을 읽어 화면에 넘기고, 바뀔 때마다 기기에 저장한다.
class DualCardApp extends StatefulWidget {
  const DualCardApp({super.key, required this.store});

  final ProfileStore store;

  @override
  State<DualCardApp> createState() => _DualCardAppState();
}

class _DualCardAppState extends State<DualCardApp> {
  ProfileLibrary? _library;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final library = await widget.store.load();
      if (!mounted) return;
      setState(() => _library = library);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  Future<void> _update(ProfileLibrary library) async {
    setState(() => _library = library);
    await widget.store.save(library);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: appDisplayName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB)),
        useMaterial3: true,
      ),
      home: _library != null
          ? LibraryPage(library: _library!, onChanged: _update)
          : Scaffold(
              body: Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text('명함을 불러오지 못했습니다.\n$_error'),
                      ),
              ),
            ),
    );
  }
}
