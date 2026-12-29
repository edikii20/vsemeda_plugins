import 'package:debug_panel/src/infrastructure/debug_network_faults.dart';
import 'package:debug_panel/src/widgets/debug_section.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class NetworkFaultsSection extends StatefulWidget {
  const NetworkFaultsSection({super.key});

  @override
  State<NetworkFaultsSection> createState() => _NetworkFaultsSectionState();
}

class _NetworkFaultsSectionState extends State<NetworkFaultsSection> {
  late final _filterController = TextEditingController(
    text: DebugNetworkFaults.urlFilter,
  );

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  void _reset() {
    DebugNetworkFaults.reset();
    _filterController.clear();
  }

  static String _delayLabel(Duration delay) =>
      delay == Duration.zero ? 'выкл' : '${delay.inSeconds} с';

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => DebugSection(
        title: 'Сетевые запросы',
        icon: Icons.wifi_tethering_error,
        accent: DebugNetworkFaults.isActive ? Colors.orangeAccent : null,
        trailing: DebugNetworkFaults.isActive
            ? IconButton(
                tooltip: 'Сбросить',
                icon: const Icon(
                  Icons.restart_alt,
                  color: Colors.white70,
                  size: 18,
                ),
                onPressed: _reset,
              )
            : null,
        children: [
          const _Caption(
            title: 'Задержка',
            subtitle: 'Пауза перед отправкой каждого запроса',
          ),
          _Chips(
            children: [
              for (final delay in DebugNetworkFaults.delays)
                _Chip(
                  label: _delayLabel(delay),
                  selected: DebugNetworkFaults.delay == delay,
                  onSelected: () => DebugNetworkFaults.setDelay(delay),
                ),
            ],
          ),
          const _Caption(
            title: 'Ошибка',
            subtitle:
                'Запрос не уходит на сервер и завершается выбранной '
                'ошибкой. Таймаут ждёт время таймаута запроса',
          ),
          _Chips(
            children: [
              _Chip(
                label: 'выкл',
                selected: DebugNetworkFaults.fault == null,
                onSelected: () => DebugNetworkFaults.setFault(null),
              ),
              for (final fault in DebugNetworkFault.values)
                _Chip(
                  label: fault.label,
                  selected: DebugNetworkFaults.fault == fault,
                  onSelected: () => DebugNetworkFaults.setFault(fault),
                ),
            ],
          ),
          if (DebugNetworkFaults.fault != null) ...[
            const _Caption(
              title: 'Вероятность ошибки',
              subtitle: 'Остальные запросы проходят как обычно',
            ),
            _Chips(
              children: [
                for (final chance in DebugNetworkFaults.chances)
                  _Chip(
                    label: '$chance%',
                    selected: DebugNetworkFaults.chance == chance,
                    onSelected: () => DebugNetworkFaults.setChance(chance),
                  ),
              ],
            ),
          ],
          const _Caption(
            title: 'Только для запросов',
            subtitle: 'Часть URL, например /cart. Пусто — все запросы',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
            child: TextField(
              controller: _filterController,
              onChanged: DebugNetworkFaults.setUrlFilter,
              autocorrect: false,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: const InputDecoration(
                hintText: 'Все запросы',
                hintStyle: TextStyle(color: Colors.white38),
                prefixIcon: Icon(
                  Icons.filter_alt_outlined,
                  color: Colors.white38,
                  size: 18,
                ),
                isDense: true,
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: Color(0xff3A3A40)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.white54),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            child: Text(
              DebugNetworkFaults.isActive
                  ? 'Затронуто запросов: ${DebugNetworkFaults.hits}. '
                        'Пока режим включён, кнопка панели обведена оранжевым'
                  : 'Выключено — запросы идут как обычно',
              style: TextStyle(
                color: DebugNetworkFaults.isActive
                    ? Colors.orangeAccent
                    : Colors.white54,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Wrap(spacing: 6, runSpacing: 6, children: children),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      labelStyle: TextStyle(
        color: selected ? Colors.black : Colors.white,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onSelected(),
      selectedColor: const Color(0xffA48BFF),
      backgroundColor: const Color(0xff1B1B1F),
      side: const BorderSide(color: Color(0xff2D2D38)),
    );
  }
}
