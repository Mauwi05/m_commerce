import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/product_model.dart';

/// Servicio que administra la colección `products` en Cloud Firestore en tiempo real.
class ProductService {
  // Instancia singleton de la base de datos Cloud Firestore.
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Referencia tipada a la colección raíz `products`.
  CollectionReference<Map<String, dynamic>> get _productsRef =>
      _firestore.collection('products');

  /// Publica un nuevo producto en Firestore.
  Future<void> createProduct(ProductModel product) async {
    await _productsRef.add(product.toMap());
  }

  /// Devuelve un Stream en tiempo real del catálogo ordenado del más reciente al más antiguo.
  Stream<List<ProductModel>> getProductsStream({String? category}) {
    Query<Map<String, dynamic>> query = _productsRef.orderBy(
      'createdAt',
      descending: true,
    );

    if (category != null && category != 'todo') {
      query = query.where('category', isEqualTo: category);
    }

    return query.snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => ProductModel.fromMap(doc.id, doc.data()))
          .toList();
    });
  }

  /// Devuelve en tiempo real únicamente los productos marcados como Drop (Edición Limitada).
  Stream<List<ProductModel>> getDropsStream() {
    return _productsRef
        .where('isDrop', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => ProductModel.fromMap(doc.id, doc.data()))
          .toList();
    });
  }

  /// Devuelve en tiempo real las publicaciones creadas por un vendedor específico.
  Stream<List<ProductModel>> getSellerProductsStream(String sellerId) {
    return _productsRef
        .where('sellerId', isEqualTo: sellerId)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => ProductModel.fromMap(doc.id, doc.data()))
          .toList();
    });
  }

  /// Elimina un producto por su ID de documento en Firestore.
  Future<void> deleteProduct(String productId) async {
    await _productsRef.doc(productId).delete();
  }
}
