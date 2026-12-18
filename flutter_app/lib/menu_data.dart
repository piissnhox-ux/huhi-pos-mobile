class ModifierOption {
  final String name;
  final int price;
  final bool available;
  const ModifierOption(this.name, this.price, {this.available = true});
}

class ModifierGroup {
  final String id;
  final String name;
  final bool required;
  final int maxSelect;
  final bool allowQuantity;
  final List<ModifierOption> options;
  const ModifierGroup({
    required this.id,
    required this.name,
    required this.required,
    required this.maxSelect,
    required this.allowQuantity,
    required this.options,
  });
}

class MenuItemData {
  final String id;
  final String categoryId;
  final String name;
  final int price;
  final String description;
  final String image;
  final List<String> modifierIds;
  final bool available;
  final bool isCustom;

  const MenuItemData({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.price,
    this.description = '',
    this.image = '',
    this.modifierIds = const [],
    this.available = true,
    this.isCustom = false,
  });

  MenuItemData copyWith({int? price, bool? available, String? name, String? image}) => MenuItemData(
        id: id,
        categoryId: categoryId,
        name: name ?? this.name,
        price: price ?? this.price,
        description: description,
        image: image ?? this.image,
        modifierIds: modifierIds,
        available: available ?? this.available,
        isCustom: isCustom,
      );
}

class MenuCategoryData {
  final String id;
  final String name;
  final List<MenuItemData> items;
  const MenuCategoryData(this.id, this.name, this.items);
}

const Map<String, ModifierGroup> kModifierGroups = {
  'VNMOG2026120709210583698': ModifierGroup(
    id: 'VNMOG2026120709210583698',
    name: 'Sốt Tê Cay',
    required: true,
    maxSelect: 1,
    allowQuantity: false,
    options: [
      ModifierOption('Lắc sốt luôn đi sốp (dưới 2km)', 0),
      ModifierOption('Để sốt riêng (trên 2km)', 0),
    ],
  ),
  'VNMOG2026120616331039711': ModifierGroup(
    id: 'VNMOG2026120616331039711',
    name: 'Thêm tóp mỡ',
    required: false,
    maxSelect: 1,
    allowQuantity: false,
    options: [ModifierOption('Tóp mỡ', 9000)],
  ),
  'VNMOD20261123065908091210': ModifierGroup(
    id: 'VNMOD20261123065908091210',
    name: 'Sốt chấm',
    required: false,
    maxSelect: 1,
    allowQuantity: false,
    options: [
      ModifierOption('Tương ớt + mayonaise (mặc định)', 0),
      ModifierOption('Tương ớt', 0),
    ],
  ),
  'VNMOD20261123065908086333': ModifierGroup(
    id: 'VNMOD20261123065908086333',
    name: 'Mức độ cay',
    required: true,
    maxSelect: 1,
    allowQuantity: false,
    options: [
      ModifierOption('Lắc bột ớt - cay nhẹ (mặc định)', 0),
      ModifierOption('Lắc bột ớt - cay nhiều', 0),
      ModifierOption('Lắc phô mai', 2000),
      ModifierOption('Lắc chung sốt tê cay (Dưới 2km)', 3000),
      ModifierOption('Để riêng sốt tê cay (Trên 2km)', 3000),
    ],
  ),
  'VNMOD20261123065908064966': ModifierGroup(
    id: 'VNMOD20261123065908064966',
    name: 'Topping',
    required: false,
    maxSelect: 7,
    allowQuantity: true,
    options: [
      ModifierOption('Chà bông', 6000),
      ModifierOption('Trứng cút', 5000),
      ModifierOption('Sốt (Mayonnaise + Tương ớt)', 5000),
      ModifierOption('Dầu hành', 4000),
      ModifierOption('Đậu đũa', 6000),
      ModifierOption('Rau răm', 4000),
    ],
  ),
  'VNMOD20261123065908046939': ModifierGroup(
    id: 'VNMOD20261123065908046939',
    name: 'Topping',
    required: false,
    maxSelect: 1,
    allowQuantity: false,
    options: [ModifierOption('Lắc phô mai nhee', 3000)],
  ),
  'VNMOD20261123065908038656': ModifierGroup(
    id: 'VNMOD20261123065908038656',
    name: 'Mức độ cay',
    required: true,
    maxSelect: 1,
    allowQuantity: false,
    options: [
      ModifierOption('Không cay', 0),
      ModifierOption('Cay nhẹ', 0),
      ModifierOption('Cay nhiều', 0),
    ],
  ),
  'VNMOD20261123065908011577': ModifierGroup(
    id: 'VNMOD20261123065908011577',
    name: 'Topping',
    required: false,
    maxSelect: 16,
    allowQuantity: true,
    options: [
      ModifierOption('mì thêm (1/2 vắt)', 7000),
      ModifierOption('1 Trứng ốp la', 6000),
      ModifierOption('6 Cá viên', 5000),
      ModifierOption('6 Bò viên', 5000),
      ModifierOption('6 tôm viên', 5000),
      ModifierOption('2 trứng cút chiên', 5000),
      ModifierOption('5 Đậu hủ', 5000),
      ModifierOption('3 Xúc Xích hồ lô', 8000),
      ModifierOption('3 Phô mai viên', 9000),
      ModifierOption('3 Bánh bao thả lẩu', 13000),
      ModifierOption('3 Tôm hùm viên', 8000),
      ModifierOption('3 Chả mực xoắn ốc', 11000),
      ModifierOption('1 Bánh gà phô mai', 11000),
      ModifierOption('4 Chả cá cốm xanh', 9000),
      ModifierOption('2 Đậu hủ cá phô mai', 12000),
      ModifierOption('3 Ốc nhồi hải sản', 10000),
    ],
  ),
};

const List<MenuCategoryData> kBaseCategories = [
  MenuCategoryData('tiet-kiem', 'Ăn Vặt Tiết Kiệm', [
    MenuItemData(id: 'combo-tk-1', categoryId: 'tiet-kiem', name: 'Combo Tiết Kiệm 1', price: 75000, modifierIds: ['VNMOD20261123065908064966', 'VNMOG2026120616331039711']),
    MenuItemData(id: 'combo-tk-2', categoryId: 'tiet-kiem', name: 'Combo Tiết Kiệm 2', price: 90000, modifierIds: ['VNMOD20261123065908086333', 'VNMOD20261123065908064966', 'VNMOG2026120616331039711']),
    MenuItemData(id: 'combo-tk-3', categoryId: 'tiet-kiem', name: 'Combo Tiết Kiệm 3', price: 90000, modifierIds: ['VNMOD20261123065908086333', 'VNMOD20261123065908064966', 'VNMOG2026120616331039711']),
  ]),
  MenuCategoryData('bac-thao', 'Đậu Hủ Trứng Bắc Thảo', [
    MenuItemData(id: 'bt-3', categoryId: 'bac-thao', name: 'Đậu Hủ Trứng Bắc Thảo - 3 Cục', price: 25000, modifierIds: ['VNMOG2026120616331039711']),
    MenuItemData(id: 'bt-6', categoryId: 'bac-thao', name: 'Đậu Hủ Trứng Bắc Thảo - 6 Cục', price: 50000, modifierIds: ['VNMOD20261123065908064966', 'VNMOG2026120616331039711']),
    MenuItemData(id: 'bt-12', categoryId: 'bac-thao', name: 'Đậu Hủ Trứng Bắc Thảo - 12 Cục', price: 95000, modifierIds: ['VNMOD20261123065908064966', 'VNMOG2026120616331039711']),
    MenuItemData(id: 'bt-24', categoryId: 'bac-thao', name: 'Đậu Hủ Trứng Bắc Thảo - 24 Cục', price: 185000, modifierIds: ['VNMOD20261123065908064966', 'VNMOG2026120616331039711']),
  ]),
  MenuCategoryData('dau-hu-lac', 'Đậu Hủ Lắc', [
    MenuItemData(id: 'dau-ngay', categoryId: 'dau-hu-lac', name: 'Đậu Ngậy Vân Nam', price: 32000, modifierIds: ['VNMOD20261123065908086333', 'VNMOG2026120616331039711']),
    MenuItemData(id: 'dau-mam', categoryId: 'dau-hu-lac', name: 'Đậu Hủ Mắm', price: 20000, modifierIds: ['VNMOD20261123065908064966', 'VNMOG2026120616331039711']),
    MenuItemData(id: 'dau-cha', categoryId: 'dau-hu-lac', name: 'Đậu Hủ Dầu Chà', price: 30000, modifierIds: ['VNMOD20261123065908064966', 'VNMOG2026120616331039711']),
    MenuItemData(id: 'dau-bo', categoryId: 'dau-hu-lac', name: 'Đậu Hủ Sốt Bò', price: 32000, modifierIds: ['VNMOG2026120616331039711']),
    MenuItemData(id: 'dau-te-cay', categoryId: 'dau-hu-lac', name: 'Đậu Hủ Sốt Tê Cay', price: 32000, modifierIds: ['VNMOG2026120616331039711']),
  ]),
  MenuCategoryData('dau-hu-hap', 'Đậu Hủ Hấp', [
    MenuItemData(id: 'hap-khong-trung', categoryId: 'dau-hu-hap', name: 'Đậu Hủ Hấp (Không Trứng Cút)', price: 15000, modifierIds: ['VNMOD20261123065908064966']),
    MenuItemData(id: 'hap-trung-cut', categoryId: 'dau-hu-hap', name: 'Đậu Hủ Hấp (Trứng Cút)', price: 18000, modifierIds: ['VNMOD20261123065908064966']),
  ]),
  MenuCategoryData('mi-xao', 'Mì Xào', [
    MenuItemData(id: 'mi-rau-muong', categoryId: 'mi-xao', name: 'Mì Xào Rau Muống', price: 15000, modifierIds: ['VNMOD20261123065908038656', 'VNMOD20261123065908011577', 'VNMOG2026120616331039711']),
    MenuItemData(id: 'mi-vien-chien', categoryId: 'mi-xao', name: 'Mì Xào Viên Chiên', price: 23000, modifierIds: ['VNMOD20261123065908038656', 'VNMOD20261123065908011577', 'VNMOG2026120616331039711']),
    MenuItemData(id: 'mi-op-la', categoryId: 'mi-xao', name: 'Mì Xào Viên Chiên - Ốp La', price: 29000, modifierIds: ['VNMOD20261123065908038656', 'VNMOD20261123065908011577', 'VNMOG2026120616331039711']),
    MenuItemData(id: 'mi-thap-cam', categoryId: 'mi-xao', name: 'Mì Xào Viên Chiên Thập Cẩm', price: 45000, modifierIds: ['VNMOD20261123065908038656', 'VNMOD20261123065908011577', 'VNMOG2026120616331039711']),
  ]),
  MenuCategoryData('vien-chien-sot', 'Viên Chiên (sốt)', [
    MenuItemData(id: 'vc-mam-toi', categoryId: 'vien-chien-sot', name: 'Viên Chiên Thập Cẩm Mắm Tỏi', price: 75000, modifierIds: ['VNMOD20261123065908091210', 'VNMOG2026120616331039711']),
    MenuItemData(id: 'vc-te-cay', categoryId: 'vien-chien-sot', name: 'Viên Chiên Thập Cẩm Tê Cay', price: 77000, modifierIds: ['VNMOG2026120709210583698', 'VNMOG2026120616331039711']),
  ]),
  MenuCategoryData('vien-chien-khac', 'Các Loại Viên Chiên Khác', [
    MenuItemData(id: 'combo-vc-1', categoryId: 'vien-chien-khac', name: 'Combo Viên Chiên 1', price: 30000, modifierIds: ['VNMOD20261123065908091210']),
    MenuItemData(id: 'combo-vc-2', categoryId: 'vien-chien-khac', name: 'Combo Viên Chiên 2', price: 30000, modifierIds: ['VNMOD20261123065908091210']),
    MenuItemData(id: 'combo-vc-3', categoryId: 'vien-chien-khac', name: 'Combo Viên Chiên 3', price: 30000, modifierIds: ['VNMOD20261123065908091210']),
    MenuItemData(id: 'banh-ga', categoryId: 'vien-chien-khac', name: 'Bánh Gà Phô Mai', price: 22000, modifierIds: ['VNMOD20261123065908091210']),
    MenuItemData(id: 'dau-hu-ca-pm', categoryId: 'vien-chien-khac', name: 'Đậu Hủ Cá Phô Mai', price: 24000, modifierIds: ['VNMOD20261123065908091210']),
    MenuItemData(id: 'sua-tuoi-chien', categoryId: 'vien-chien-khac', name: 'Bánh Sữa Tươi Chiên', price: 20000, modifierIds: ['VNMOD20261123065908091210']),
    MenuItemData(id: 'khoai-mo-chien', categoryId: 'vien-chien-khac', name: 'Bánh Khoai Mỡ Chiên', price: 20000, modifierIds: ['VNMOD20261123065908046939']),
  ]),
  MenuCategoryData('nuoc', 'Nước', [
    MenuItemData(id: 'tra-tac', categoryId: 'nuoc', name: 'Trà Tắc', price: 15000),
    MenuItemData(id: 'tra-tac-thai-xanh', categoryId: 'nuoc', name: 'Trà Tắc Thái Xanh', price: 20000),
    MenuItemData(id: 'chanh-day', categoryId: 'nuoc', name: 'Nước Chanh Dây Tươi', price: 25000),
  ]),
  MenuCategoryData('topping-nuoc-cham', 'Topping & Nước chấm', [
    MenuItemData(id: 'top-mo', categoryId: 'topping-nuoc-cham', name: 'Tóp Mỡ', price: 9000),
    MenuItemData(id: 'trung-op-la', categoryId: 'topping-nuoc-cham', name: 'Trứng ốp la', price: 6000),
    MenuItemData(id: 'cha-bong', categoryId: 'topping-nuoc-cham', name: 'Chà bông', price: 6000),
    MenuItemData(id: 'dau-dua', categoryId: 'topping-nuoc-cham', name: 'Đậu đũa', price: 6000),
    MenuItemData(id: 'trung-cut', categoryId: 'topping-nuoc-cham', name: 'Trứng cút', price: 5000),
    MenuItemData(id: 'dau-hanh', categoryId: 'topping-nuoc-cham', name: 'Dầu hành', price: 4000),
    MenuItemData(id: 'sot-tac', categoryId: 'topping-nuoc-cham', name: 'Sốt tắc', price: 5000),
    MenuItemData(id: 'mayo', categoryId: 'topping-nuoc-cham', name: 'Mayonnaise', price: 4000),
    MenuItemData(id: 'tuong-ot', categoryId: 'topping-nuoc-cham', name: 'Tương ớt', price: 3000),
  ]),
];
