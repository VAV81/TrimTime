-- Обновление URL аватаров в базе данных
-- Этот скрипт обновляет URL аватаров для существующих записей
-- Используйте этот скрипт, если у вас уже есть загруженные аватары в Storage

-- Обновляем URL для мастеров
-- Замените 'YOUR_PROJECT_URL' на ваш реальный URL из Supabase
UPDATE barbers
SET avatar_url = CONCAT(
  'https://uvaxflkatflsekpymhds.supabase.co/storage/v1/object/public/avatars/',
  (SELECT name FROM storage.objects 
   WHERE bucket_id = 'avatars' 
   AND name LIKE CONCAT('barber_', barbers.id::text, '_%')
   ORDER BY created_at DESC 
   LIMIT 1)
)
WHERE EXISTS (
  SELECT 1 FROM storage.objects 
  WHERE bucket_id = 'avatars' 
  AND name LIKE CONCAT('barber_', barbers.id::text, '_%')
);

-- Обновляем URL для клиентов
UPDATE clients
SET avatar_url = CONCAT(
  'https://uvaxflkatflsekpymhds.supabase.co/storage/v1/object/public/avatars/',
  (SELECT name FROM storage.objects 
   WHERE bucket_id = 'avatars' 
   AND name LIKE CONCAT('client_', clients.id::text, '_%')
   ORDER BY created_at DESC 
   LIMIT 1)
)
WHERE EXISTS (
  SELECT 1 FROM storage.objects 
  WHERE bucket_id = 'avatars' 
  AND name LIKE CONCAT('client_', clients.id::text, '_%')
);

-- Проверяем результат
SELECT 
  'barbers' as table_name,
  id,
  name,
  avatar_url
FROM barbers
WHERE avatar_url IS NOT NULL
UNION ALL
SELECT 
  'clients' as table_name,
  id,
  name,
  avatar_url
FROM clients
WHERE avatar_url IS NOT NULL;

-- Примечание: 
-- Если у вас файлы в подпапке avatars/avatars/, используйте:
-- 'https://uvaxflkatflsekpymhds.supabase.co/storage/v1/object/public/avatars/avatars/'
-- вместо
-- 'https://uvaxflkatflsekpymhds.supabase.co/storage/v1/object/public/avatars/'

