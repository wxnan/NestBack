import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:provider/provider.dart';
import '../item/item_detail_page.dart';
import '../../providers/item_provider.dart';
import '../../providers/space_provider.dart';
import '../../widgets/space_target_selector.dart';
import '../../providers/attribute_provider.dart';
import '../../providers/house_provider.dart';
import '../../database/database.dart';

class TotalValueItemsPage extends StatefulWidget {
  const TotalValueItemsPage({super.key});

  @override
  State<TotalValueItemsPage> createState() => _TotalValueItemsPageState();
}

class _TotalValueItemsPageState extends State<TotalValueItemsPage> {
  bool _isSelectionMode = false;
  final Set<String> _selectedItemIds = {};

  void _toggleSelectionMode() {
    setState(() {
      _isSelectionMode = !_isSelectionMode;
      if (!_isSelectionMode) {
        _selectedItemIds.clear();
      }
    });
  }

  void _toggleItemSelection(String itemId) {
    setState(() {
      if (_selectedItemIds.contains(itemId)) {
        _selectedItemIds.remove(itemId);
        if (_selectedItemIds.isEmpty) {
          _isSelectionMode = false;
        }
      } else {
        _selectedItemIds.add(itemId);
      }
    });
  }

  void _selectAll(List<Item> items) {
    setState(() {
      final allSelected = items.isNotEmpty &&
          items.every((item) => _selectedItemIds.contains(item.id));
      if (allSelected) {
        _selectedItemIds.clear();
      } else {
        _selectedItemIds.addAll(items.map((item) => item.id));
      }
    });
  }

  Future<void> _batchMoveItems(BuildContext context, ItemProvider itemProvider,
      SpaceProvider spaceProvider) async {
    final selectedItems = itemProvider.allItems
        .where((item) => _selectedItemIds.contains(item.id))
        .toList();
    if (selectedItems.isEmpty) return;

    final result = await SpaceTargetSelector.show(
      context: context,
      spaceProvider: spaceProvider,
      houseId: selectedItems.first.houseId,
      title: '选择目标空间',
      itemCount: selectedItems.length,
    );

    if (result != null) {
      for (final item in selectedItems) {
        await itemProvider.moveItem(item, result);
      }
      _toggleSelectionMode();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已移动 ${selectedItems.length} 个物品')),
        );
      }
    }
  }

  Future<void> _batchDeleteItems(BuildContext context, ItemProvider itemProvider,
      SpaceProvider spaceProvider) async {
    final selectedItems = itemProvider.allItems
        .where((item) => _selectedItemIds.contains(item.id))
        .toList();
    if (selectedItems.isEmpty) return;

    final isFromRecycleOrTrash = selectedItems.every((item) {
      final space = spaceProvider.spaces.firstWhere(
        (s) => s.id == item.spaceId,
        orElse: () => Space(
            id: '',
            houseId: '',
            name: '',
            type: '',
            parentId: null,
            icon: null,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now()),
      );
      return space.type == 'recycle' || space.type == 'trash';
    });

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isFromRecycleOrTrash ? '彻底删除' : '移至回收站'),
        content: Text(isFromRecycleOrTrash
            ? '确定彻底删除选中的 ${selectedItems.length} 个物品吗？此操作不可恢复。'
            : '确定将选中的 ${selectedItems.length} 个物品移至回收站吗？'),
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
    );

    if (confirmed ?? false) {
      for (final item in selectedItems) {
        if (isFromRecycleOrTrash) {
          await itemProvider.permanentDeleteItem(item);
        } else {
          await itemProvider.deleteItem(item);
        }
      }
      _toggleSelectionMode();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已处理 ${selectedItems.length} 个物品')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer3<HouseProvider, ItemProvider, SpaceProvider>(
      builder: (context, houseProvider, itemProvider, spaceProvider, _) {
        final currentHouse = houseProvider.currentHouse;
        if (currentHouse == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final items = itemProvider.items
            .where((item) => item.houseId == currentHouse.id && item.price != null)
            .toList();

        items.sort((a, b) {
          final totalA = (a.price ?? 0) * a.quantity;
          final totalB = (b.price ?? 0) * b.quantity;
          return totalB.compareTo(totalA);
        });

        return PopScope(
          canPop: !_isSelectionMode,
          onPopInvokedWithResult: (bool didPop, Object? result) {
            if (!didPop && _isSelectionMode) {
              _toggleSelectionMode();
            }
          },
          child: Scaffold(
            appBar: _isSelectionMode
                ? AppBar(
                    leading: IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: _toggleSelectionMode,
                    ),
                    title: Text('已选择 ${_selectedItemIds.length} 个物品'),
                    actions: [
                      IconButton(
                        icon: const Icon(Icons.select_all),
                        onPressed: () => _selectAll(items),
                        tooltip: '全选',
                      ),
                      IconButton(
                        icon: const Icon(Icons.drive_file_move),
                        onPressed: _selectedItemIds.isEmpty
                            ? null
                            : () => _batchMoveItems(context, itemProvider, spaceProvider),
                        tooltip: '移动',
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: _selectedItemIds.isEmpty
                            ? null
                            : () => _batchDeleteItems(context, itemProvider, spaceProvider),
                        tooltip: '删除',
                      ),
                    ],
                  )
                : AppBar(
                    title: const Text('物品总价'),
                  ),
            body: items.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.attach_money_outlined, size: 64, color: Colors.grey[400]),
                        const SizedBox(height: 16),
                        Text(
                          '暂无已估值的物品',
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return _buildSummaryCard(context, items);
                      }
                      return _buildItemCard(context, items[index - 1], itemProvider, spaceProvider);
                    },
                  ),
          ),
        );
      },
    );
  }

  Widget _buildSummaryCard(BuildContext context, List<Item> items) {
    // 计算所有物品的总价
    double totalPrice = 0;
    for (var item in items) {
      totalPrice += (item.price ?? 0) * item.quantity;
    }

    // 需要异步获取每个物品的购买日期并计算日均成本
    return FutureBuilder<List<DateTime?>>(
      future: Future.wait(items.map((item) => _getPurchaseDate(item.id))),
      builder: (context, snapshot) {
        double totalDailyCost = 0;

        if (snapshot.hasData) {
          final purchaseDates = snapshot.data!;
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);

          for (int i = 0; i < items.length; i++) {
            final item = items[i];
            final purchaseDate = purchaseDates[i];
            if (purchaseDate != null) {
              final purchaseDay = DateTime(
                purchaseDate.year,
                purchaseDate.month,
                purchaseDate.day,
              );
              final daysOwned = today.difference(purchaseDay).inDays;
              if (daysOwned >= 0) {
                final itemTotalPrice = (item.price ?? 0) * item.quantity;
                totalDailyCost += itemTotalPrice / (daysOwned == 0 ? 1 : daysOwned);
              }
            }
          }
        }

        return Card(
          margin: const EdgeInsets.only(bottom: 16),
          color: Theme.of(context).colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '物品总价',
                        style: TextStyle(
                          fontSize: 14,
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '¥${totalPrice >= 10000 ? totalPrice.toInt() : totalPrice.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '日均成本',
                        style: TextStyle(
                          fontSize: 14,
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        totalDailyCost > 0
                            ? '¥${totalDailyCost.toStringAsFixed(2)}'
                            : '--',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildItemCard(BuildContext context, Item item, ItemProvider itemProvider, SpaceProvider spaceProvider) {
    final totalPrice = (item.price ?? 0) * item.quantity;
    final isSelected = _selectedItemIds.contains(item.id);

    if (_isSelectionMode) {
      return Card(
        margin: const EdgeInsets.only(bottom: 12),
        color: isSelected ? Theme.of(context).colorScheme.primaryContainer : null,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: ListTile(
          leading: Checkbox(
            value: isSelected,
            onChanged: (value) => _toggleItemSelection(item.id),
          ),
          title: Text(item.name),
          subtitle: Text(
            '¥${totalPrice >= 10000 ? totalPrice.toInt() : totalPrice.toStringAsFixed(2)}',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w500,
            ),
          ),
          onTap: () => _toggleItemSelection(item.id),
        ),
      );
    }

    return Slidable(
      key: ValueKey(item.id),
      endActionPane: ActionPane(
        motion: const ScrollMotion(),
        extentRatio: 0.3,
        children: [
          SlidableAction(
            onPressed: (ctx) => _handleIncrementUsage(ctx, item),
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
            // icon: Icons.add,
            label: '使用+1',
            borderRadius: BorderRadius.circular(12),
          ),
        ],
      ),
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ItemDetailPage(item: item),
              ),
            );
          },
          onLongPress: () {
            _toggleSelectionMode();
            _toggleItemSelection(item.id);
          },
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                _buildItemImage(context, item),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      _buildOwnershipInfo(context, item, totalPrice),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    '¥${totalPrice >= 10000 ? totalPrice.toInt() : totalPrice.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleIncrementUsage(BuildContext context, Item item) async {
    final attributeProvider = context.read<AttributeProvider>();
    final itemProvider = context.read<ItemProvider>();

    // 如果属性列表未加载，先加载
    if (attributeProvider.attributes.isEmpty) {
      await attributeProvider.loadAttributes();
    }

    final usageCountAttr = attributeProvider.attributes.firstWhere(
      (a) => a.name == '使用次数',
      orElse: () => Attribute(
        id: '',
        houseId: '',
        name: '',
        type: '',
        hint: null,
        options: null,
        required: false,
        sortOrder: 0,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );

    // 检查物品是否已有使用次数属性值
    final attrs = await itemProvider.getItemAttributes(item.id);
    bool hasUsageCount = false;
    if (usageCountAttr.id.isNotEmpty && item.categoryId != null) {
      final db = context.read<AppDatabase>();
      final links = await (db.select(db.categoryAttributes)
            ..where((t) => t.categoryId.equals(item.categoryId!))
            ..where((t) => t.attributeId.equals(usageCountAttr.id)))
          .get();
      hasUsageCount = links.isNotEmpty;
    }

    if (!hasUsageCount) {
      if (!context.mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('提示'),
          content: const Text('该物品没有"使用次数"属性，无法记录使用次数。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('确定'),
            ),
          ],
        ),
      );
      return;
    }

    final currentValueStr = attrs[usageCountAttr.id];
    final currentValue = int.tryParse(currentValueStr ?? '') ?? 0;
    final newValue = currentValue + 1;

    await itemProvider.setItemAttributeValue(item.id, usageCountAttr.id, newValue.toString());
  }

  Widget _buildOwnershipInfo(BuildContext context, Item item, double totalPrice) {
    return FutureBuilder<(DateTime?, int?)>(
      future: Future.wait([
        _getPurchaseDate(item.id),
        _getUsageCount(item.id),
      ]).then((results) => (results[0] as DateTime?, results[1] as int?)),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Text(
            '单价 ¥${item.price?.toStringAsFixed(2) ?? "0.00"} × ${item.quantity}',
            style: TextStyle(color: Colors.grey[600], fontSize: 13),
          );
        }

        final purchaseDate = snapshot.data!.$1;
        final usageCount = snapshot.data!.$2;

        final children = <Widget>[];

        if (purchaseDate == null && usageCount == null) {
          children.add(
            Text(
              '¥${item.price?.toStringAsFixed(2) ?? "0.00"} × ${item.quantity}件',
              style: TextStyle(color: Colors.grey[600], fontSize: 13),
            ),
          );
        }

        if (purchaseDate != null) {
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          final purchaseDay = DateTime(purchaseDate.year, purchaseDate.month, purchaseDate.day);
          final daysOwned = today.difference(purchaseDay).inDays;

          if (daysOwned >= 0) {
            final dailyCost = totalPrice / (daysOwned == 0 ? 1 : daysOwned);
            children.add(
              Text(
                '¥${dailyCost.toStringAsFixed(2)} × $daysOwned天',
                style: TextStyle(color: Colors.grey[600], fontSize: 13),
                overflow: TextOverflow.ellipsis,
              ),
            );
          }
        }

        if (usageCount != null && usageCount > 0) {
          final costPerUse = totalPrice / usageCount;
          children.add(
            Text(
              '¥${costPerUse.toStringAsFixed(2)} × $usageCount次',
              style: TextStyle(color: Colors.grey[600], fontSize: 13),
              overflow: TextOverflow.ellipsis,
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        );
      },
    );
  }

  Future<DateTime?> _getPurchaseDate(String itemId) async {
    final attributeProvider = context.read<AttributeProvider>();
    final itemProvider = context.read<ItemProvider>();

    final purchaseDateAttr = attributeProvider.attributes.firstWhere(
      (a) => a.name == '购买日期',
      orElse: () => Attribute(
        id: '',
        houseId: '',
        name: '',
        type: '',
        hint: null,
        options: null,
        required: false,
        sortOrder: 0,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );

    if (purchaseDateAttr.id.isEmpty) return null;

    final attrs = await itemProvider.getItemAttributes(itemId);
    final dateStr = attrs[purchaseDateAttr.id];
    if (dateStr == null || dateStr.isEmpty) return null;

    try {
      return DateTime.parse(dateStr);
    } catch (_) {
      return null;
    }
  }

  Future<int?> _getUsageCount(String itemId) async {
    final attributeProvider = context.read<AttributeProvider>();
    final itemProvider = context.read<ItemProvider>();

    final usageCountAttr = attributeProvider.attributes.firstWhere(
      (a) => a.name == '使用次数',
      orElse: () => Attribute(
        id: '',
        houseId: '',
        name: '',
        type: '',
        hint: null,
        options: null,
        required: false,
        sortOrder: 0,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );

    if (usageCountAttr.id.isEmpty) return null;

    final attrs = await itemProvider.getItemAttributes(itemId);
    final countStr = attrs[usageCountAttr.id];
    if (countStr == null || countStr.isEmpty) return null;

    return int.tryParse(countStr);
  }

  Widget _buildItemImage(BuildContext context, Item item) {
    if (item.imagePath != null && item.imagePath!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.file(
          File(item.imagePath!),
          width: 48,
          height: 48,
          fit: BoxFit.cover,
        ),
      );
    }
    return _buildItemIcon(item.category);
  }

  Widget _buildItemIcon(String? category) {
    final icons = {
      '食品': Icons.local_dining,
      '药品': Icons.medication,
      '日用品': Icons.cleaning_services,
      '数码': Icons.devices,
      '美妆': Icons.spa,
    };
    final colors = {
      '食品': Colors.amber,
      '药品': Colors.green,
      '日用品': Colors.blue,
      '数码': Colors.purple,
      '美妆': Colors.pink,
    };

    final iconData = icons[category] ?? Icons.inventory_2;
    final iconColor = colors[category] ?? Colors.grey;

    return CircleAvatar(
      backgroundColor: iconColor.withOpacity(0.15),
      radius: 24,
      child: Icon(iconData, color: iconColor),
    );
  }
}
