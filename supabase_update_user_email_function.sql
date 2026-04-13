-- Функция для обновления email пользователя в auth.users
-- Эта функция должна быть выполнена в Supabase SQL Editor
-- Требует настройки безопасности (RLS и права доступа)

-- Создаем функцию для обновления email пользователя
CREATE OR REPLACE FUNCTION update_user_email(new_email TEXT)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Обновляем email в auth.users для текущего пользователя
  UPDATE auth.users
  SET 
    email = new_email,
    email_confirmed_at = NOW(),
    updated_at = NOW()
  WHERE id = auth.uid();
  
  -- Проверяем, что обновление произошло
  IF NOT FOUND THEN
    RAISE EXCEPTION 'User not found';
  END IF;
END;
$$;

-- Предоставляем права на выполнение функции аутентифицированным пользователям
GRANT EXECUTE ON FUNCTION update_user_email(TEXT) TO authenticated;

-- Комментарий: Эта функция обновляет email пользователя напрямую в auth.users
-- и автоматически подтверждает его (email_confirmed_at = NOW())
-- Используется для синхронизации email с номером телефона

