part of '../../../main.dart';

class StoreInfoView extends StatelessWidget {
  const StoreInfoView({super.key, required this.info, required this.onClick});
  final StoreInfo info;
  final VoidCallback onClick;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        info.name,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
      ),
      Text(info.address, style: const TextStyle(fontSize: 13)),
      Wrap(
        children: [
          if (info.instore) const Text('● In store eating'),
          if (info.driveThrough) const Text('● Drive Through'),
        ],
      ),
      FilledButton.icon(
        onPressed: onClick,
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xfff5f5f5),
          foregroundColor: Colors.black,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        icon: const Icon(Icons.circle, size: 12),
        label: const Text(
          'Get Directions',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    ],
  );
}
