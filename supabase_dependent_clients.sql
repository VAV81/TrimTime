-- Таблица зависимых клиентов (родственники, дети и т.д.)
CREATE TABLE IF NOT EXISTS dependent_clients (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    parent_client_id UUID NOT NULL REFERENCES clients(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    phone TEXT,
    relationship TEXT, -- 'son', 'daughter', 'brother', 'sister', 'other'
    notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Индексы
CREATE INDEX IF NOT EXISTS idx_dependent_clients_parent ON dependent_clients(parent_client_id);

-- Добавляем поле в appointments для указания кто именно записывается
ALTER TABLE appointments ADD COLUMN IF NOT EXISTS dependent_client_id UUID REFERENCES dependent_clients(id) ON DELETE SET NULL;
ALTER TABLE appointments ADD COLUMN IF NOT EXISTS client_name TEXT; -- Имя клиента на момент записи

-- Комментарии
COMMENT ON COLUMN appointments.dependent_client_id IS 'ID зависимого клиента, если запись не для владельца аккаунта';
COMMENT ON COLUMN appointments.client_name IS 'Имя клиента на момент записи (себя или родственника)';

-- RLS политики для dependent_clients
ALTER TABLE dependent_clients ENABLE ROW LEVEL SECURITY;

-- Клиенты видят только своих зависимых
DROP POLICY IF EXISTS "dependent_clients_select_policy" ON dependent_clients;
CREATE POLICY "dependent_clients_select_policy" ON dependent_clients
FOR SELECT USING (
  parent_client_id = auth.uid()
);

-- Клиенты могут создавать своих зависимых
DROP POLICY IF EXISTS "dependent_clients_insert_policy" ON dependent_clients;
CREATE POLICY "dependent_clients_insert_policy" ON dependent_clients
FOR INSERT WITH CHECK (
  parent_client_id = auth.uid()
);

-- Клиенты могут обновлять своих зависимых
DROP POLICY IF EXISTS "dependent_clients_update_policy" ON dependent_clients;
CREATE POLICY "dependent_clients_update_policy" ON dependent_clients
FOR UPDATE USING (
  parent_client_id = auth.uid()
);

-- Клиенты могут удалять своих зависимых
DROP POLICY IF EXISTS "dependent_clients_delete_policy" ON dependent_clients;
CREATE POLICY "dependent_clients_delete_policy" ON dependent_clients
FOR DELETE USING (
  parent_client_id = auth.uid()
);

-- Пример данных (опционально)
-- INSERT INTO dependent_clients (parent_client_id, name, relationship) 
-- SELECT id, 'Иван Петров', 'son' FROM clients LIMIT 1;
