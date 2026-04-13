import 'package:flutter/foundation.dart';
import '../models/barber.dart';
import '../services/supabase_service.dart';
import '../exceptions/app_exceptions.dart';

class BarbersProvider with ChangeNotifier {
  final SupabaseService supabaseService;
  
  List<Barber> _barbers = [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  AppException? _error;
  bool _hasMore = true;
  int _currentPage = 0;
  static const int _pageSize = 10;

  BarbersProvider(this.supabaseService);

  List<Barber> get barbers => _barbers;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  AppException? get error => _error;
  bool get hasError => _error != null;
  bool get hasMore => _hasMore;

  Future<void> loadBarbers({bool refresh = false}) async {
    if (refresh) {
      _currentPage = 0;
      _barbers = [];
      _hasMore = true;
    }

    if (_isLoading || _isLoadingMore) return;

    if (_currentPage == 0) {
      _isLoading = true;
    } else {
      _isLoadingMore = true;
    }
    _error = null;
    notifyListeners();

    try {
      final newBarbers = await supabaseService.getBarbersPage(
        page: _currentPage,
        pageSize: _pageSize,
      );

      if (refresh) {
        _barbers = newBarbers;
      } else {
        _barbers.addAll(newBarbers);
      }

      _hasMore = newBarbers.length == _pageSize;
      if (newBarbers.isNotEmpty) {
        _currentPage++;
      }

      _error = null;
    } catch (e) {
      _error = e is AppException ? e : DataException(e.toString());
    } finally {
      _isLoading = false;
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> loadMore() async {
    if (_hasMore && !_isLoadingMore && !_isLoading) {
      await loadBarbers();
    }
  }

  Future<void> refresh() async {
    await loadBarbers(refresh: true);
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}

