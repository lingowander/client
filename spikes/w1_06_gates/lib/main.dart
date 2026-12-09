// SPDX-License-Identifier: GPL-3.0-only

import 'package:material_ui/material_ui.dart';

import 'src/gate1_page.dart';
import 'src/gate2_page.dart';
import 'src/gate3_page.dart';
import 'src/placeholders.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const W1App());
}

class W1App extends StatelessWidget {
  const W1App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'W1-06 gates',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF245C66)),
        brightness: Brightness.dark,
      ),
      home: const RootPage(),
    );
  }
}

class RootPage extends StatefulWidget {
  const RootPage({super.key});

  @override
  State<RootPage> createState() => _RootPageState();
}

class _RootPageState extends State<RootPage> {
  var _index = 0;
  StageImages? _images;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final root = findPlaceholderRoot();
    if (root == null) {
      setState(() => _error = '找不到 assets/placeholder');
      return;
    }
    final images = await StageImages.load(
      PlaceholderSet(root: root, low: false),
    );
    if (!mounted) return;
    setState(() => _images = images);
  }

  @override
  Widget build(BuildContext context) {
    final images = _images;
    final pages = <Widget>[
      const Gate1Page(),
      const Gate2Page(),
      if (images == null)
        Center(child: Text(_error?.toString() ?? '正在读占位图'))
      else
        Gate3Page(images: images),
    ];
    return Scaffold(
      body: pages[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.keyboard), label: '输入法'),
          NavigationDestination(icon: Icon(Icons.mic), label: '音频'),
          NavigationDestination(icon: Icon(Icons.layers), label: '图层'),
        ],
      ),
    );
  }
}
