import 'package:flutter/material.dart';
import '../database/database.dart';
import '../providers/space_provider.dart';

/// 可复用的空间目标选择器。
///
/// 参考物品详情页“选择位置”的底部弹窗样式，展示“待整理”空间和树形结构的空间列表，
/// 并在用户确认后返回选中的空间 ID。
class SpaceTargetSelector {
  static Future<String?> show({
    required BuildContext context,
    required SpaceProvider spaceProvider,
    required String houseId,
    String title = '选择目标位置',
    String? excludedSpaceId,
    int itemCount = 1,
  }) async {
    await spaceProvider.loadSpaces(houseId);
    final allSpaces = spaceProvider.getAllSpacesExceptSpecial(houseId);
    final pendingSpace = spaceProvider.getPendingSpace(houseId);

    if (!context.mounted) return null;

    return await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _SpaceTargetSelectorSheet(
        title: title,
        allSpaces: allSpaces,
        pendingSpace: pendingSpace,
        excludedSpaceId: excludedSpaceId,
        itemCount: itemCount,
      ),
    );
  }

  static IconData _getSpaceIcon(String? iconName, String type) {
    if (iconName != null) {
      switch (iconName) {
        case '文件夹':
          return Icons.folder;
        case '房间':
          return Icons.meeting_room;
        case '容器':
          return Icons.inventory_2;
        case '箱子':
          return Icons.luggage;
        case '书架':
          return Icons.book;
        case '抽屉':
          return Icons.view_agenda;
        case '柜子':
          return Icons.store;
        case '盒子':
          return Icons.inbox;
        case '沙发':
          return Icons.weekend;
        case '床':
          return Icons.bed;
        case '餐具':
          return Icons.restaurant;
        case '马桶':
          return Icons.wc;
      }
    }
    switch (type) {
      case 'room':
        return Icons.meeting_room;
      case 'container':
        return Icons.inventory_2;
      case 'sub_container':
        return Icons.luggage;
      case 'pending':
        return Icons.pending_actions;
      case 'trash':
        return Icons.delete;
      case 'recycle':
        return Icons.delete_outline;
      default:
        return Icons.folder;
    }
  }

  static String _getSpaceTypeName(String type) {
    switch (type) {
      case 'room':
        return '房间';
      case 'container':
        return '容器';
      case 'sub_container':
        return '子容器';
      case 'pending':
        return '待整理';
      case 'trash':
        return '垃圾桶';
      case 'recycle':
        return '回收站';
      default:
        return type;
    }
  }
}

class _SpaceTargetSelectorSheet extends StatefulWidget {
  final String title;
  final List<Space> allSpaces;
  final Space? pendingSpace;
  final String? excludedSpaceId;
  final int itemCount;

  const _SpaceTargetSelectorSheet({
    required this.title,
    required this.allSpaces,
    this.pendingSpace,
    this.excludedSpaceId,
    required this.itemCount,
  });

  @override
  State<_SpaceTargetSelectorSheet> createState() =>
      _SpaceTargetSelectorSheetState();
}

class _SpaceTargetSelectorSheetState extends State<_SpaceTargetSelectorSheet> {
  String? _pendingSelectedSpaceId;

  Future<bool> _showConfirmDialog(String targetSpaceName) async {
    final itemText = widget.itemCount > 1 ? '${widget.itemCount} 个物品' : '物品';
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('移动物品'),
            content: Text('确定将$itemText移动到 "$targetSpaceName" 吗？'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('确定'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _selectSpace(Space space) async {
    if (space.id == widget.excludedSpaceId) return;

    setState(() {
      _pendingSelectedSpaceId = space.id;
    });

    final navigator = Navigator.of(context);
    final confirmed = await _showConfirmDialog(space.name);
    if (confirmed && mounted) {
      navigator.pop(space.id);
    } else {
      setState(() {
        _pendingSelectedSpaceId = null;
      });
    }
  }

  Future<void> _selectPendingSpace() async {
    final pendingSpace = widget.pendingSpace;
    if (pendingSpace == null) return;

    setState(() {
      _pendingSelectedSpaceId = pendingSpace.id;
    });

    final navigator = Navigator.of(context);
    final confirmed = await _showConfirmDialog('待整理');
    if (confirmed && mounted) {
      navigator.pop(pendingSpace.id);
    } else {
      setState(() {
        _pendingSelectedSpaceId = null;
      });
    }
  }

  List<Widget> _buildSpaceTreeItems(String? parentId, int level) {
    final children = widget.allSpaces.where((s) => s.parentId == parentId).toList();
    return children.map((space) {
      final subChildren =
          widget.allSpaces.where((s) => s.parentId == space.id).toList();
      final isSelected = _pendingSelectedSpaceId == space.id;
      final isExcluded = space.id == widget.excludedSpaceId;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.only(left: 16.0 * level + 16, right: 16),
            leading: Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: isExcluded
                  ? Colors.grey[400]
                  : isSelected
                      ? Theme.of(context).colorScheme.primary
                      : Colors.grey,
            ),
            title: Text(
              space.name,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isExcluded ? Colors.grey[400] : null,
              ),
            ),
            subtitle: Text(
              SpaceTargetSelector._getSpaceTypeName(space.type),
              style: TextStyle(
                color: isExcluded ? Colors.grey[400] : null,
              ),
            ),
            trailing: subChildren.isNotEmpty
                ? Icon(
                    SpaceTargetSelector._getSpaceIcon(null, space.type),
                    size: 18,
                    color: isExcluded ? Colors.grey[400] : Colors.grey,
                  )
                : null,
            onTap: isExcluded ? null : () => _selectSpace(space),
          ),
          ..._buildSpaceTreeItems(space.id, level + 1),
        ],
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final pendingSpace = widget.pendingSpace;
    final isPendingSelected = _pendingSelectedSpaceId == pendingSpace?.id;

    return DraggableScrollableSheet(
      initialChildSize: 0.5,
      minChildSize: 0.3,
      maxChildSize: 0.8,
      expand: false,
      builder: (context, scrollController) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Text(
                  widget.title,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.all(8),
              children: [
                if (pendingSpace != null)
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.only(left: 16, right: 16),
                    leading: Icon(
                      isPendingSelected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: isPendingSelected
                          ? Theme.of(context).colorScheme.primary
                          : Colors.grey,
                    ),
                    title: Text(
                      '待整理',
                      style: TextStyle(
                        fontWeight: isPendingSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                    trailing: const Icon(Icons.inbox, size: 18, color: Colors.grey),
                    onTap: _selectPendingSpace,
                  ),
                ..._buildSpaceTreeItems(null, 0),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
