import 'package:flutter/foundation.dart';
import '../models/appointment.dart';
import '../services/supabase_service.dart';
import '../exceptions/app_exceptions.dart' as app_exceptions;
import 'package:supabase_flutter/supabase_flutter.dart';

class AppointmentsProvider with ChangeNotifier {
  final SupabaseService supabaseService;
  
  List<Appointment> _appointments = [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  app_exceptions.AppException? _error;
  bool _hasMore = true;
  int _currentPage = 0;
  static const int _pageSize = 10;
  String? _clientId;

  AppointmentsProvider(this.supabaseService);

  List<Appointment> get appointments => _appointments;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  app_exceptions.AppException? get error => _error;
  bool get hasError => _error != null;
  bool get hasMore => _hasMore;

  Future<void> loadAppointments({bool refresh = false}) async {
    if (refresh) {
      _currentPage = 0;
      _appointments = [];
      _hasMore = true;
    }

    if (_isLoading || _isLoadingMore) return;

    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      _error = app_exceptions.AuthException.userNotFound();
      notifyListeners();
      return;
    }

    _clientId = userId;

    if (_currentPage == 0) {
      _isLoading = true;
    } else {
      _isLoadingMore = true;
    }
    _error = null;
    notifyListeners();

    try {
      final allAppointments = await supabaseService.getAppointmentsForClient(_clientId!);
      
      // Простая пагинация на клиенте
      final startIndex = _currentPage * _pageSize;
      final endIndex = startIndex + _pageSize;
      
      if (startIndex < allAppointments.length) {
        final newAppointments = allAppointments.sublist(
          startIndex,
          endIndex > allAppointments.length ? allAppointments.length : endIndex,
        );
        
        if (refresh) {
          _appointments = newAppointments;
        } else {
          _appointments.addAll(newAppointments);
        }
        
        _hasMore = endIndex < allAppointments.length;
        _currentPage++;
      } else {
        _hasMore = false;
      }
      
      _error = null;
    } catch (e) {
      _error = e is app_exceptions.AppException 
          ? e 
          : app_exceptions.DataException(e.toString());
    } finally {
      _isLoading = false;
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> loadMore() async {
    if (_hasMore && !_isLoadingMore && !_isLoading) {
      await loadAppointments();
    }
  }

  Future<void> refresh() async {
    await loadAppointments(refresh: true);
  }

  Future<void> cancelAppointment(String appointmentId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await supabaseService.cancelAppointment(appointmentId);
      await refresh();
    } catch (e) {
      _error = e is app_exceptions.AppException 
          ? e 
          : app_exceptions.DataException(e.toString());
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}

