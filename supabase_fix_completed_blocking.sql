-- Обновление логики блокировки для завершенных записей
-- Completed записи теперь тоже блокируют время навсегда

-- 1. Удаляем старый уникальный индекс (только для scheduled)
DROP INDEX IF EXISTS unique_active_appointments;

-- 2. Создаем новый уникальный индекс для всех блокирующих записей
-- Включает: scheduled (активные) и completed (завершенные)
-- Исключает: cancelled (отмененные) и no_show (не пришел)
CREATE UNIQUE INDEX IF NOT EXISTS unique_blocking_appointments 
ON appointments (barber_id, date_time) 
WHERE status IN ('scheduled', 'completed');

-- Комментарий для понимания
COMMENT ON INDEX unique_blocking_appointments IS 
'Предотвращает двойное бронирование: мастер не может иметь две блокирующие записи (scheduled или completed) на одно время. Отмененные записи не участвуют в уникальности.';

-- 3. Проверяем, что RPC функция уже обновлена (должна быть из supabase_update_completed_logic.sql)
-- Если нет - выполните сначала supabase_update_completed_logic.sql
