// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'TrimTime';

  @override
  String get welcome => 'Добро пожаловать в TrimTime!';

  @override
  String get login => 'Вход';

  @override
  String get loginTitle => 'Вход в TrimTime';

  @override
  String get registration => 'Регистрация';

  @override
  String get phoneNumber => 'Номер телефона';

  @override
  String get password => 'Пароль';

  @override
  String get enterPhone => 'Введите номер телефона';

  @override
  String get phoneTooShort => 'Номер телефона слишком короткий';

  @override
  String get passwordTooShort => 'Слишком короткий пароль';

  @override
  String get signIn => 'Войти';

  @override
  String get signOut => 'Выйти';

  @override
  String get profile => 'Профиль';

  @override
  String get home => 'Главная';

  @override
  String get barbers => 'Мастера';

  @override
  String get appointments => 'Записи';

  @override
  String get findBarber => 'Найти мастера';

  @override
  String get findBarberDescription => 'Выберите мастера и запишитесь на услугу';

  @override
  String get myAppointments => 'Мои записи';

  @override
  String get myAppointmentsDescription => 'Просмотрите свои предстоящие записи';

  @override
  String get ourBarbers => 'Наши мастера';

  @override
  String get selectBarber => 'Выберите мастера';

  @override
  String get noBarbersAvailable => 'Нет доступных мастеров';

  @override
  String get noAppointments => 'Нет записей';

  @override
  String get roleNotDefined => 'Роль пользователя не определена';

  @override
  String get error => 'Ошибка';

  @override
  String get loading => 'Загрузка...';

  @override
  String get cancel => 'Отмена';

  @override
  String get save => 'Сохранить';

  @override
  String get delete => 'Удалить';

  @override
  String get edit => 'Редактировать';

  @override
  String get close => 'Закрыть';

  @override
  String get retry => 'Повторить';

  @override
  String get errorOccurred => 'Произошла ошибка';

  @override
  String get checkConnection => 'Проверьте подключение к интернету';

  @override
  String get tryAgain => 'Попробуйте еще раз';
}
