import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

void main() => runApp(const MixerApp());

/// Minimaler Art-Net Sender (ArtDmx, UDP Port 6454).
class ArtNetSender {
  static const port = 6454;
  RawDatagramSocket? _socket;
  int _seq = 0;

  Future<void> open(InternetAddress bindAddress) async {
    close();
    final s = await RawDatagramSocket.bind(bindAddress, 0);
    s.broadcastEnabled = true;
    _socket = s;
  }

  void close() {
    _socket?.close();
    _socket = null;
  }

  /// [universe] = 15 bit Port-Address (Net/SubUni).
  void send(InternetAddress target, int universe, Uint8List data) {
    final s = _socket;
    if (s == null) return;
    _seq = _seq % 255 + 1;
    final pkt = Uint8List(18 + 512);
    pkt.setAll(0, 'Art-Net'.codeUnits); // ID
    pkt[7] = 0;
    pkt[8] = 0x00; // OpCode ArtDmx 0x5000 (little endian)
    pkt[9] = 0x50;
    pkt[10] = 0; // ProtVer hi
    pkt[11] = 14; // ProtVer lo
    pkt[12] = _seq;
    pkt[13] = 0; // physical
    pkt[14] = universe & 0xFF; // SubUni
    pkt[15] = (universe >> 8) & 0x7F; // Net
    pkt[16] = 512 >> 8; // length hi
    pkt[17] = 512 & 0xFF;
    pkt.setRange(18, 18 + 512, data);
    s.send(pkt, target, port);
  }
}

class NetIf {
  final String label;
  final InternetAddress address;
  NetIf(this.label, this.address);
}

class MixerApp extends StatelessWidget {
  const MixerApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'FaderNet',
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(useMaterial3: true)
            .copyWith(colorScheme: ColorScheme.dark(primary: Colors.amber)),
        home: const MixerPage(),
      );
}

class MixerPage extends StatefulWidget {
  const MixerPage({super.key});
  @override
  State<MixerPage> createState() => _MixerPageState();
}

class _MixerPageState extends State<MixerPage> {
  final sender = ArtNetSender();
  final data = Uint8List(512);
  final values = ValueNotifier<int>(0); // rebuild trigger for fader values
  List<NetIf> interfaces = [];
  NetIf? selected;
  int universe = 0;
  final targetCtl = TextEditingController(text: '255.255.255.255');
  final uniCtl = TextEditingController(text: '0');
  Timer? timer;
  String? error;

  @override
  void initState() {
    super.initState();
    _loadInterfaces();
    // Art-Net: send DMX continuously (keep-alive), here at 30 Hz.
    timer = Timer.periodic(const Duration(milliseconds: 33), (_) => _send());
  }

  @override
  void dispose() {
    timer?.cancel();
    sender.close();
    super.dispose();
  }

  Future<void> _loadInterfaces() async {
    final list = <NetIf>[NetIf('All (0.0.0.0)', InternetAddress.anyIPv4)];
    try {
      for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
        for (final a in i.addresses) {
          list.add(NetIf('${i.name} – ${a.address}', a));
        }
      }
    } catch (e) {
      error = '$e';
    }
    setState(() {
      interfaces = list;
      selected = list.firstWhere((i) => !i.address.isLoopback && i.address != InternetAddress.anyIPv4,
          orElse: () => list.first);
    });
    _bind();
  }

  Future<void> _bind() async {
    final s = selected;
    if (s == null) return;
    try {
      await sender.open(s.address);
      setState(() => error = null);
    } catch (e) {
      setState(() => error = 'Socket error: $e');
    }
  }

  void _send() {
    final t = InternetAddress.tryParse(targetCtl.text.trim());
    if (t == null) return;
    try {
      sender.send(t, universe, data);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('FaderNet · Art-Net Fader Desk'),
        actions: [
          IconButton(
            tooltip: 'All faders to 0',
            icon: const Icon(Icons.power_settings_new),
            onPressed: () {
              data.fillRange(0, 512, 0);
              values.value++;
            },
          ),
          IconButton(
            tooltip: 'Reload interfaces',
            icon: const Icon(Icons.refresh),
            onPressed: _loadInterfaces,
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(spacing: 16, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SizedBox(
              width: 300,
              child: DropdownButtonFormField<NetIf>(
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Network interface', border: OutlineInputBorder(), isDense: true),
                initialValue: selected,
                items: [for (final i in interfaces) DropdownMenuItem(value: i, child: Text(i.label, overflow: TextOverflow.ellipsis))],
                onChanged: (v) {
                  setState(() => selected = v);
                  _bind();
                },
              ),
            ),
            SizedBox(
              width: 200,
              child: TextField(
                controller: uniCtl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Universe (0–32767)', border: OutlineInputBorder(), isDense: true),
                onChanged: (v) => universe = (int.tryParse(v) ?? 0).clamp(0, 32767),
              ),
            ),
            SizedBox(
              width: 180,
              child: TextField(
                controller: targetCtl,
                decoration: const InputDecoration(labelText: 'Target IP (broadcast/unicast)', border: OutlineInputBorder(), isDense: true),
              ),
            ),
            if (error != null) Text(error!, style: const TextStyle(color: Colors.redAccent)),
          ]),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: 512,
            itemExtent: 56,
            itemBuilder: (_, ch) => ChannelFader(
              channel: ch,
              notifier: values,
              get: () => data[ch],
              set: (v) {
                data[ch] = v;
                values.value++;
              },
            ),
          ),
        ),
      ]),
    );
  }
}

class ChannelFader extends StatelessWidget {
  final int channel;
  final ValueNotifier<int> notifier;
  final int Function() get;
  final void Function(int) set;
  const ChannelFader({super.key, required this.channel, required this.notifier, required this.get, required this.set});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ValueListenableBuilder<int>(
      valueListenable: notifier,
      builder: (_, _, _) {
        final v = get();
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Column(children: [
            Text('$v', style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
            const SizedBox(height: 4),
            Expanded(
              child: LayoutBuilder(builder: (_, c) {
                void update(double dy) => set((255 * (1 - dy / c.maxHeight)).round().clamp(0, 255));
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanDown: (d) => update(d.localPosition.dy),
                  onPanUpdate: (d) => update(d.localPosition.dy),
                  onDoubleTap: () => set(0),
                  child: CustomPaint(size: Size.infinite, painter: _FaderPainter(v / 255, scheme.primary)),
                );
              }),
            ),
            const SizedBox(height: 4),
            Text('${channel + 1}', style: const TextStyle(fontWeight: FontWeight.bold)),
          ]),
        );
      },
    );
  }
}

class _FaderPainter extends CustomPainter {
  final double level;
  final Color color;
  _FaderPainter(this.level, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final track = RRect.fromRectAndRadius(Rect.fromLTWH(cx - 3, 0, 6, size.height), const Radius.circular(3));
    canvas.drawRRect(track, Paint()..color = Colors.white12);
    final y = size.height * (1 - level);
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(cx - 3, y, cx + 3, size.height), const Radius.circular(3)),
        Paint()..color = color.withValues(alpha: 0.6));
    final knob = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, y.clamp(10, size.height - 10)), width: 32, height: 20), const Radius.circular(4));
    canvas.drawRRect(knob, Paint()..color = color);
    canvas.drawLine(Offset(cx - 12, knob.center.dy), Offset(cx + 12, knob.center.dy), Paint()..color = Colors.black..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_FaderPainter o) => o.level != level;
}
