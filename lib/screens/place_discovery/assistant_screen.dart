import 'package:flutter/material.dart';

import '../../services/city_pack_repository.dart';
import 'widgets/offline_assistant_sheet.dart';

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final _cities = CityPackRepository.shared.index;
  String? _cityId;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Travel assistant')),
    body: SafeArea(
      child: FutureBuilder<Map<String, dynamic>>(
        future: _cities,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final cities = snapshot.data ?? const {};
          if (cities.isEmpty) {
            return const Center(
              child: Text('Destination packs are unavailable here.'),
            );
          }
          final city = cities[_cityId] as Map?;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: MenuAnchor(
                  menuChildren: [
                    for (final entry in cities.entries)
                      MenuItemButton(
                        onPressed: () => setState(() => _cityId = entry.key),
                        child: Text((entry.value as Map)['name'] as String),
                      ),
                  ],
                  builder: (context, controller, _) => Semantics(
                    label: 'Destination',
                    child: OutlinedButton(
                      onPressed: () => controller.isOpen
                          ? controller.close()
                          : controller.open(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              city?['name'] as String? ?? 'Choose destination',
                            ),
                          ),
                          const Icon(Icons.arrow_drop_down_rounded),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (city != null)
                Expanded(
                  child: OfflineAssistantSheet(
                    key: ValueKey(_cityId),
                    cityId: _cityId!,
                    cityName: city['name'] as String,
                    persistHistory: true,
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    'Choose a destination to ask about places, interests and trip planning.',
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}
