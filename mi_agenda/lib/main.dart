import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:device_calendar/device_calendar.dart';
import 'package:app_links/app_links.dart';
import 'package:quick_actions/quick_actions.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext c) => MaterialApp(
      title: 'Mi Agenda',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const Home());
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  List<Map> events = [], money = [], counters = [];
  late SharedPreferences prefs;
  final cal = DeviceCalendarPlugin();
  bool ready = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    prefs = await SharedPreferences.getInstance();
    List<Map> ld(String k) =>
        (jsonDecode(prefs.getString(k) ?? '[]') as List).cast<Map>();
    events = ld('events');
    money = ld('money');
    counters = ld('counters');
    setState(() => ready = true);
    // Atajos: gastos://add?type=gasto  |  quick actions al mantener el icono
    final links = AppLinks();
    links.uriLinkStream.listen(_handleUri);
    final first = await links.getInitialLink();
    if (first != null) _handleUri(first);
    const qa = QuickActions();
    qa.initialize(_quick);
    qa.setShortcutItems(const [
      ShortcutItem(type: 'gasto', localizedTitle: 'Añadir gasto'),
      ShortcutItem(type: 'ingreso', localizedTitle: 'Añadir ingreso'),
      ShortcutItem(type: 'evento', localizedTitle: 'Nueva actividad'),
    ]);
  }

  void _handleUri(Uri u) => _quick(u.queryParameters['type'] ?? 'gasto');
  void _quick(String t) {
    if (t == 'evento' || t == 'ausencia' || t == 'trabajo') {
      setState(() => tab = 0);
      addEvent(t);
    } else if (t == 'contador') {
      setState(() => tab = 2);
      addCounter();
    } else {
      setState(() => tab = 1);
      addMoney(t);
    }
  }

  void save() {
    prefs.setString('events', jsonEncode(events));
    prefs.setString('money', jsonEncode(money));
    prefs.setString('counters', jsonEncode(counters));
    setState(() {});
  }

  Future<String?> ask(String title, List<String> fields) async {
    final ctrls = fields.map((_) => TextEditingController()).toList();
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text(title),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < fields.length; i++)
                  TextField(
                      controller: ctrls[i],
                      decoration: InputDecoration(labelText: fields[i]),
                      keyboardType: fields[i] == 'Importe'
                          ? TextInputType.number
                          : TextInputType.text)
              ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('Cancelar')),
                FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Guardar'))
              ],
            ));
    return ok == true ? ctrls.map((e) => e.text).join('|') : null;
  }

  Future<DateTime?> pickDate() => showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100));

  Future<void> addEvent(String kind) async {
    final r = await ask('Nueva $kind', ['Título']);
    if (r == null) return;
    final d = await pickDate();
    if (d == null) return;
    final ev = {'title': '[$kind] $r', 'date': d.toIso8601String()};
    events.add(ev);
    save();
    await _toCalendar(ev);
  }

  Future<void> _toCalendar(Map ev) async {
    var p = await cal.hasPermissions();
    if (!(p.data ?? false)) await cal.requestPermissions();
    final cs = await cal.retrieveCalendars();
    final c = cs.data?.firstWhere((x) => !(x.isReadOnly ?? true),
        orElse: () => cs.data!.first);
    if (c == null) return;
    final d = DateTime.parse(ev['date']);
    final start = tz.TZDateTime.from(d, tz.local);
    await cal.createOrUpdateEvent(Event(c.id,
        title: ev['title'],
        start: start,
        end: start.add(const Duration(hours: 1)),
        allDay: true));
  }

  Future<void> addMoney(String type) async {
    final r = await ask('Nuevo $type', ['Concepto', 'Importe']);
    if (r == null) return;
    final p = r.split('|');
    money.add({
      'type': type,
      'concept': p[0],
      'amount': double.tryParse(p[1].replaceAll(',', '.')) ?? 0,
      'date': DateTime.now().toIso8601String()
    });
    save();
  }

  Future<void> addCounter() async {
    final r = await ask('Nuevo contador', ['Evento']);
    if (r == null) return;
    final d = await pickDate();
    if (d == null) return;
    counters.add({'name': r, 'date': d.toIso8601String()});
    save();
  }

  @override
  Widget build(BuildContext context) {
    if (!ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final pages = [_calendarPage(), _moneyPage(), _countersPage()];
    return Scaffold(
      appBar: AppBar(title: const Text('Mi Agenda')),
      body: pages[tab],
      bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.calendar_month), label: 'Calendario'),
            NavigationDestination(icon: Icon(Icons.euro), label: 'Finanzas'),
            NavigationDestination(icon: Icon(Icons.timer), label: 'Contadores'),
          ]),
      floatingActionButton: PopupMenuButton<String>(
        icon: const CircleAvatar(child: Icon(Icons.add)),
        onSelected: _quick,
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'evento', child: Text('Actividad')),
          PopupMenuItem(value: 'ausencia', child: Text('Ausencia')),
          PopupMenuItem(value: 'trabajo', child: Text('Día de trabajo')),
          PopupMenuItem(value: 'gasto', child: Text('Gasto')),
          PopupMenuItem(value: 'ingreso', child: Text('Ingreso')),
          PopupMenuItem(value: 'contador', child: Text('Contador')),
        ],
      ),
    );
  }

  Widget _calendarPage() {
    final s = [...events]..sort((a, b) => a['date'].compareTo(b['date']));
    return ListView(children: [
      for (final e in s)
        ListTile(
            title: Text(e['title']),
            subtitle: Text(DateFormat.yMMMEd('es').format(DateTime.parse(e['date']))),
            trailing: IconButton(
                icon: const Icon(Icons.delete),
                onPressed: () {
                  events.remove(e);
                  save();
                }))
    ]);
  }

  Widget _moneyPage() {
    final now = DateTime.now();
    final m = money.where((x) {
      final d = DateTime.parse(x['date']);
      return d.month == now.month && d.year == now.year;
    });
    double ing = 0, gas = 0;
    for (final x in m) {
      x['type'] == 'ingreso' ? ing += x['amount'] : gas += x['amount'];
    }
    return ListView(children: [
      Card(
          child: ListTile(
              title: Text('Balance del mes: ${(ing - gas).toStringAsFixed(2)} €'),
              subtitle: Text('Ingresos $ing  ·  Gastos $gas'))),
      for (final x in money.reversed)
        ListTile(
            leading: Icon(x['type'] == 'ingreso' ? Icons.add_circle : Icons.remove_circle,
                color: x['type'] == 'ingreso' ? Colors.green : Colors.red),
            title: Text(x['concept']),
            trailing: Text('${x['amount']} €'),
            onLongPress: () {
              money.remove(x);
              save();
            })
    ]);
  }

  Widget _countersPage() => ListView(children: [
        for (final c in counters)
          ListTile(
              title: Text(c['name']),
              trailing: Text(
                  '${DateTime.parse(c['date']).difference(DateTime.now()).inDays + 1} días',
                  style: Theme.of(context).textTheme.titleLarge),
              onLongPress: () {
                counters.remove(c);
                save();
              })
      ]);
}
