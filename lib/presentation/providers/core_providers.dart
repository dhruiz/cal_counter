import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/app_database.dart';
import '../../data/home_widget/android_home_screen_widget.dart';
import '../../data/ocr/mlkit_text_recognizer.dart';
import '../../data/repositories/category_repository_impl.dart';
import '../../data/repositories/cooking_pot_repository_impl.dart';
import '../../data/repositories/drift_transaction_runner.dart';
import '../../data/repositories/food_repository_impl.dart';
import '../../data/repositories/inventory_repository_impl.dart';
import '../../data/repositories/meal_repository_impl.dart';
import '../../data/repositories/purchase_repository_impl.dart';
import '../../data/repositories/recipe_repository_impl.dart';
import '../../data/repositories/scale_repository_impl.dart';
import '../../data/repositories/shopping_list_repository_impl.dart';
import '../../domain/repositories/category_repository.dart';
import '../../domain/repositories/cooking_pot_repository.dart';
import '../../domain/repositories/food_repository.dart';
import '../../domain/repositories/inventory_repository.dart';
import '../../domain/repositories/meal_repository.dart';
import '../../domain/repositories/purchase_repository.dart';
import '../../domain/repositories/recipe_repository.dart';
import '../../domain/repositories/scale_repository.dart';
import '../../domain/repositories/shopping_list_repository.dart';
import '../../domain/repositories/transaction_runner.dart';
import '../../domain/services/home_screen_widget.dart';
import '../../domain/services/label_text_recognizer.dart';
import '../../domain/usecases/add_food_to_meal.dart';
import '../../domain/usecases/add_ingredients_to_shopping_list.dart';
import '../../domain/usecases/cart.dart';
import '../../domain/usecases/create_meal_if_not_exists.dart';
import '../../domain/usecases/food_registration.dart';
import '../../domain/usecases/get_price_stats.dart';
import '../../domain/usecases/inventory.dart';
import '../../domain/usecases/purge_old_purchases.dart';
import '../../domain/usecases/register_purchase.dart';
import '../../domain/usecases/save_meal_as_food.dart';
import '../../domain/usecases/scale_labels.dart';

/// Único punto de creación de la base de datos. En tests se sustituye por una
/// en memoria con `ProviderScope(overrides: [appDatabaseProvider...])`.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.dispositivo();
  ref.onDispose(db.close);
  return db;
});

final transactionRunnerProvider = Provider<TransactionRunner>(
  (ref) => DriftTransactionRunner(ref.watch(appDatabaseProvider)),
);

// Repositorios -----------------------------------------------------------------

final foodRepositoryProvider = Provider<FoodRepository>(
  (ref) => FoodRepositoryImpl(ref.watch(appDatabaseProvider)),
);

final purchaseRepositoryProvider = Provider<PurchaseRepository>(
  (ref) => PurchaseRepositoryImpl(ref.watch(appDatabaseProvider)),
);

final shoppingListRepositoryProvider = Provider<ShoppingListRepository>(
  (ref) => ShoppingListRepositoryImpl(ref.watch(appDatabaseProvider)),
);

final recipeRepositoryProvider = Provider<RecipeRepository>(
  (ref) => RecipeRepositoryImpl(ref.watch(appDatabaseProvider)),
);

final mealRepositoryProvider = Provider<MealRepository>(
  (ref) => MealRepositoryImpl(ref.watch(appDatabaseProvider)),
);

final categoryRepositoryProvider = Provider<CategoryRepository>(
  (ref) => CategoryRepositoryImpl(ref.watch(appDatabaseProvider)),
);

final cookingPotRepositoryProvider = Provider<CookingPotRepository>(
  (ref) => CookingPotRepositoryImpl(),
);

final scaleRepositoryProvider = Provider<ScaleRepository>(
  (ref) => ScaleRepositoryImpl(ref.watch(appDatabaseProvider)),
);

final inventoryRepositoryProvider = Provider<InventoryRepository>(
  (ref) => InventoryRepositoryImpl(ref.watch(appDatabaseProvider)),
);

// Casos de uso -----------------------------------------------------------------

final addFoodToMealProvider = Provider<AddFoodToMeal>(
  (ref) => AddFoodToMeal(ref.watch(mealRepositoryProvider)),
);

final createMealIfNotExistsProvider = Provider<CreateMealIfNotExists>(
  (ref) => CreateMealIfNotExists(ref.watch(mealRepositoryProvider)),
);

final saveMealAsFoodProvider = Provider<SaveMealAsFood>(
  (ref) => SaveMealAsFood(ref.watch(foodRepositoryProvider)),
);

final registerFoodInStoreProvider = Provider<RegisterFoodInStore>(
  (ref) => RegisterFoodInStore(
    ref.watch(foodRepositoryProvider),
    ref.watch(transactionRunnerProvider),
  ),
);

final saveFoodWithPackageProvider = Provider<SaveFoodWithPackage>(
  (ref) => SaveFoodWithPackage(
    ref.watch(foodRepositoryProvider),
    ref.watch(transactionRunnerProvider),
  ),
);

final registerPurchaseProvider = Provider<RegisterPurchase>(
  (ref) => RegisterPurchase(
    ref.watch(foodRepositoryProvider),
    ref.watch(purchaseRepositoryProvider),
  ),
);

final consolidateInventoryProvider = Provider<ConsolidateInventory>(
  (ref) => ConsolidateInventory(
    ref.watch(inventoryRepositoryProvider),
    ref.watch(transactionRunnerProvider),
  ),
);

final purgeOldPurchasesProvider = Provider<PurgeOldPurchases>(
  (ref) => PurgeOldPurchases(
    ref.watch(purchaseRepositoryProvider),
    inventario: ref.watch(consolidateInventoryProvider),
    tx: ref.watch(transactionRunnerProvider),
  ),
);

final recountStockProvider = Provider<RecountStock>(
  (ref) => RecountStock(ref.watch(inventoryRepositoryProvider)),
);

final spendStockProvider = Provider<SpendStock>(
  (ref) => SpendStock(ref.watch(inventoryRepositoryProvider)),
);

final registerCookingProvider = Provider<RegisterCooking>(
  (ref) => RegisterCooking(
    ref.watch(inventoryRepositoryProvider),
    ref.watch(transactionRunnerProvider),
  ),
);

final undoCookingProvider = Provider<UndoCooking>(
  (ref) => UndoCooking(ref.watch(inventoryRepositoryProvider)),
);

final getPriceStatsProvider = Provider<GetPriceStats>((ref) => GetPriceStats());

final addToCartProvider = Provider<AddToCart>(
  (ref) => AddToCart(
    ref.watch(shoppingListRepositoryProvider),
    ref.watch(purchaseRepositoryProvider),
    ref.watch(foodRepositoryProvider),
    ref.watch(transactionRunnerProvider),
  ),
);

final updateCartItemProvider = Provider<UpdateCartItem>(
  (ref) => UpdateCartItem(
    ref.watch(shoppingListRepositoryProvider),
    ref.watch(purchaseRepositoryProvider),
    ref.watch(transactionRunnerProvider),
  ),
);

final removeFromCartProvider = Provider<RemoveFromCart>(
  (ref) => RemoveFromCart(
    ref.watch(shoppingListRepositoryProvider),
    ref.watch(purchaseRepositoryProvider),
    ref.watch(transactionRunnerProvider),
  ),
);

final linkScaleCodeProvider = Provider<LinkScaleCode>(
  (ref) => LinkScaleCode(
    ref.watch(foodRepositoryProvider),
    ref.watch(scaleRepositoryProvider),
    ref.watch(transactionRunnerProvider),
  ),
);

final addIngredientsToShoppingListProvider =
    Provider<AddIngredientsToShoppingList>(
      (ref) => AddIngredientsToShoppingList(
        ref.watch(shoppingListRepositoryProvider),
        ref.watch(foodRepositoryProvider),
      ),
    );

/// OCR de etiquetas (ML Kit en el dispositivo). En tests se sustituye.
final labelRecognizerProvider = Provider<LabelTextRecognizer>(
  (ref) => MlKitLabelRecognizer(),
);

/// Widget «Balance del día» de la pantalla de inicio (Android). En tests se
/// sustituye.
final homeScreenWidgetProvider = Provider<HomeScreenWidget>(
  (ref) => AndroidHomeScreenWidget(),
);
