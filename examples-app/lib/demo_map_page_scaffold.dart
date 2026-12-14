part of 'main.dart';

class DemoMapPageScaffold extends StatelessWidget {
  const DemoMapPageScaffold({super.key, required this.id, required this.child});
  final String id;
  final Widget child;
  @override
  Widget build(BuildContext context) => Scaffold(
    drawer: Drawer(
      child: SafeArea(
        child: ListView(
          children: [
            const ListTile(
              title: Text(
                'MapConductor Demo',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            for (final group in sections.entries) ...[
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  group.key,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              for (final route in group.value)
                ListTile(
                  selected: route == id,
                  title: Text(catalog[route]!),
                  onTap: () {
                    final nav = Navigator.of(context);
                    nav.pop();
                    if (route != id) nav.pushReplacementNamed('/$route');
                  },
                ),
            ],
          ],
        ),
      ),
    ),
    body: Stack(
      fit: StackFit.expand,
      children: [
        if (id == "map-camerasync")
          Column(
            children: [
              SafeArea(
                bottom: false,
                child: Row(
                  children: [
                    Builder(
                      builder: (ctx) => IconButton(
                        icon: const Icon(Icons.menu),
                        onPressed: () => Scaffold.of(ctx).openDrawer(),
                      ),
                    ),
                    const Text("Camera Sync"),
                  ],
                ),
              ),
              Expanded(child: child),
            ],
          )
        else
          child,
        if (id != "map-camerasync")
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Card(
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  elevation: 8,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Builder(
                          builder: (ctx) => IconButton(
                            tooltip: 'Open menu',
                            icon: const Icon(Icons.menu),
                            onPressed: () => Scaffold.of(ctx).openDrawer(),
                          ),
                        ),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            key: const ValueKey('provider'),
                            initialValue: SelectedProviderStore.key,
                            decoration: const InputDecoration(
                              labelText: 'Currently used',
                              filled: true,
                            ),
                            items: [
                              for (final item in providerItems)
                                DropdownMenuItem(
                                  value: item.key,
                                  child: Row(
                                    children: [
                                      Image.asset(
                                        item.asset,
                                        width: 30,
                                        height: 30,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(item.label),
                                    ],
                                  ),
                                ),
                            ],
                            // android example-app keeps the choice across
                            // pages; the page is rebuilt on the new provider.
                            onChanged: (key) {
                              if (key == null ||
                                  key == SelectedProviderStore.key) {
                                return;
                              }
                              SelectedProviderStore.remember(key);
                              Navigator.of(context)
                                  .pushReplacementNamed('/$id');
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
