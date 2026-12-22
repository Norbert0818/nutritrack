import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/food_strings.dart';
import '../../core/l10n/account_strings.dart';
import '../../core/ui/motion.dart';
import '../../data/local/app_providers.dart';
import '../products/product_forms.dart';
import '../products/products_screen.dart';
import 'recipes_screen.dart';
import 'custom_recipes_screen.dart';

class KitchenScreen extends ConsumerWidget {
  const KitchenScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(profileProvider).lang;
    String t(String key) => FoodStrings.t(lang, key);
    return DefaultTabController(
      length: 3,
      initialIndex: 1,
      animationDuration: motionDuration(context),
      child: Scaffold(
        appBar: AppBar(
          title: Text(t('kitchen')),
          actions: [
            IconButton(
              tooltip: t('scan'),
              icon: const Icon(Icons.qr_code_scanner_rounded),
              onPressed: () => scanProduct(context, ref),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: t('recipes')),
              Tab(text: accountText(lang, 'Foods', 'Élelmiszerek', 'Alimente')),
              Tab(text: t('my_recipes')),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            RecipesScreen(embedded: true),
            ProductsScreen(embedded: true),
            CustomRecipesScreen(embedded: true),
          ],
        ),
        floatingActionButton: PressScale(
          child: FloatingActionButton.extended(
            key: const Key('kitchen-create'),
            icon: const Icon(Icons.add_rounded),
            label: Text(t('new')),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              useSafeArea: true,
              builder: (sheet) => Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading: const Icon(Icons.inventory_2_outlined),
                      title: Text(t('new_product')),
                      trailing: const Icon(Icons.arrow_forward_rounded),
                      onTap: () {
                        Navigator.pop(sheet);
                        Navigator.push(
                          context,
                          AppPageRoute(builder: (_) => const ProductForm()),
                        );
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.menu_book_outlined),
                      title: Text(t('new_recipe')),
                      trailing: const Icon(Icons.arrow_forward_rounded),
                      onTap: () {
                        Navigator.pop(sheet);
                        Navigator.push(
                          context,
                          AppPageRoute(
                            builder: (_) => const CustomRecipeForm(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
