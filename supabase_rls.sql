-- Настройка Row Level Security для TrimTime

-- Включение RLS для всех таблиц
ALTER TABLE barbers ENABLE ROW LEVEL SECURITY;
ALTER TABLE clients ENABLE ROW LEVEL SECURITY;
ALTER TABLE services ENABLE ROW LEVEL SECURITY;
ALTER TABLE appointments ENABLE ROW LEVEL SECURITY;

-- Политики для таблицы barbers (мастера видны всем)
CREATE POLICY "Barbers are viewable by everyone" ON barbers
    FOR SELECT USING (true);

CREATE POLICY "Users can insert barber data" ON barbers
    FOR INSERT WITH CHECK (auth.role() = 'authenticated');

CREATE POLICY "Only authenticated users can update barbers" ON barbers
    FOR UPDATE USING (auth.role() = 'authenticated');

CREATE POLICY "Only authenticated users can delete barbers" ON barbers
    FOR DELETE USING (auth.role() = 'authenticated');

-- Политики для таблицы clients (клиенты видят только свои данные)
CREATE POLICY "Users can view own client data" ON clients
    FOR SELECT USING (auth.uid()::text = id::text);

CREATE POLICY "Users can insert own client data" ON clients
    FOR INSERT WITH CHECK (auth.role() = 'authenticated');

CREATE POLICY "Users can update own client data" ON clients
    FOR UPDATE USING (auth.uid()::text = id::text);

-- Политики для таблицы services (услуги видны всем)
CREATE POLICY "Services are viewable by everyone" ON services
    FOR SELECT USING (true);

CREATE POLICY "Only authenticated users can manage services" ON services
    FOR ALL USING (auth.role() = 'authenticated');

-- Политики для таблицы appointments (записи видны клиенту и мастеру)
CREATE POLICY "Users can view own appointments" ON appointments
    FOR SELECT USING (
        auth.uid()::text = client_id::text OR 
        auth.uid()::text = barber_id::text
    );

CREATE POLICY "Users can create appointments" ON appointments
    FOR INSERT WITH CHECK (auth.uid()::text = client_id::text);

CREATE POLICY "Users can update own appointments" ON appointments
    FOR UPDATE USING (auth.uid()::text = client_id::text);

CREATE POLICY "Users can delete own appointments" ON appointments
    FOR DELETE USING (auth.uid()::text = client_id::text);
