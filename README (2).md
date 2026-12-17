# Bike Store: база данных магазина велосипедов

Учебный проект на PostgreSQL 16. За основу взят датасет [Bike Store Sample Database](https://www.kaggle.com/datasets/dillonmyrick/bike-store-sample-database) с Kaggle: сеть из трёх магазинов, товары, клиенты и заказы за 2016–2018 годы.

В проекте есть схема с ограничениями и индексами, аналитические запросы, оконные функции, триггер на смену статуса заказа, процедуры на PL/pgSQL, две роли с разными правами, а также примеры с транзакциями, блокировками и `EXPLAIN ANALYZE`.

## Как запустить

Для запуска нужен Docker с Docker Compose. При запуске из папки проекта:

```bash
cp .env.example .env
docker compose up -d
```

При первом запуске выполнятся все файлы из `db/init/`: будут созданы таблицы, индексы, триггер, процедуры и роли, после загрузятся данные.

Открытие консоли базы:

```bash
docker compose exec db psql -U bike_owner -d bike_store
```

Запуск любого скрипта из папки `sql/`:

```bash
docker compose exec db psql -U bike_owner -d bike_store -f /sql/01_queries.sql
```

Остановка: `docker compose down`. В случае, если нужно начать с чистой базы: `docker compose down -v`. Это важно в случае правок в `db/init/`, потому что эти файлы выполняются только на пустой базе.

## Структура

| Файл | Что внутри |
|---|---|
| `db/init/01_schema.sql` | схема `shop` и таблицы |
| `db/init/02_indexes.sql` | индексы |
| `db/init/03_trigger.sql` | проверка смены статуса и запись истории |
| `db/init/04_procedures.sql` | `create_order` и `set_order_status` |
| `db/init/05_security.sql` | роли `bike_app` и `bike_analyst` |
| `db/init/06_seed.sql` | данные |
| `sql/01_queries.sql` | аналитические запросы |
| `sql/02_window_functions.sql` | оконные функции |
| `sql/03_trigger_tests.sql` | тесты триггера |
| `sql/04_transaction_rollback.sql` | транзакции и откат |
| `sql/05_concurrency_setup.sql` | подготовка к проверке блокировок |
| `sql/06_performance.sql` | запрос с индексом и без |

## Схема

```mermaid
erDiagram
    brands ||--o{ products : has
    categories ||--o{ products : contains
    customers ||--o{ orders : places
    stores ||--o{ staffs : employs
    staffs ||--o{ orders : processes
    order_statuses ||--o{ orders : defines
    orders ||--|{ order_items : contains
    orders ||--o{ order_status_history : records
    products ||--o{ order_items : includes
    stores ||--o{ stocks : holds
    products ||--o{ stocks : stocked
```

Моменты по схеме:

- В `order_items` хранится своя `list_price`, так как цена на момент заказа не должна меняться вместе с прайсом.
- Внешний ключ `(staff_id, store_id)` не даёт оформить заказ на сотрудника из другого магазина.
- Таблица `staffs` собрана из пар «сотрудник — магазин», которые встречаются в заказах.
- Остатков на складе в датасете нет, поэтому `stocks` заполнена искусственно по формуле `(product_id * 7 + store_id * 3) % 11 + 2`. Эти данные не являются реальными, они нужны только для проверки заказов и блокировок.

## Запросы

В `01_queries.sql` лежат запросы про ассортимент и продажи: самые дорогие модели Trek, покупатели электровелосипедов, товары, которые часто берут вместе, выручка по магазинам и категориям, ни разу не проданные товары, бренды по числу проданных штук, товары дороже среднего по своей категории и постоянные клиенты (от трёх заказов).

В `02_window_functions.sql` считаются выручка по месяцам с накопительным итогом и изменением к прошлому месяцу (`SUM() OVER`, `LAG`) и топ-3 товаров в каждой категории (`DENSE_RANK`).

Помесячный отчёт ограничен мартом 2018 года, в апреле заказов резко больше обычного (125), а после него всего по несколько в месяц, и динамика теряет смысл.

## Статусы заказов

Разрешены только такие переходы:

```text
Pending    → Processing | Rejected
Processing → Completed  | Rejected
```

Остальные триггер отклоняет, а разрешённые записывает в `order_status_history`. Тесты в `03_trigger_tests.sql` выполняются внутри транзакции и в конце откатываются.

Если отклонить заказ через `set_order_status`, зарезервированный товар вернётся на склад.

## Транзакции и блокировки

`create_order` создаёт заказ и списывает остатки. Если на какую-то позицию товара не хватает, не будет сохранено ничего. Это показано в `04_transaction_rollback.sql`: сообщение `ERROR: Недостаточно товара` там ожидаемое.

Чтобы два заказа не забрали одну и ту же последнюю единицу, процедура блокирует строку остатка через `SELECT ... FOR UPDATE`. Товары обрабатываются по возрастанию `product_id`, чтобы снизить риск взаимной блокировки.

Проверка:

1. Оставить на складе одну штуку:

   ```bash
   docker compose exec db psql -U bike_owner -d bike_store -f /sql/05_concurrency_setup.sql
   ```

2. Открыть два терминала с `psql`. В первом терминале:

   ```sql
   BEGIN;
   CALL shop.create_order(1, 2, CURRENT_DATE + 3, '[{"product_id": 2, "quantity": 1}]', NULL);
   ```

3. Во втором:

   ```sql
   BEGIN;
   CALL shop.create_order(2, 3, CURRENT_DATE + 3, '[{"product_id": 2, "quantity": 1}]', NULL);
   ```

4. В первом выполнить `COMMIT`. Во втором появится ошибка о нехватке товара, после неё нужен `ROLLBACK`.

Заказ из первого терминала останется в базе, а остаток станет нулевым.

## Индекс и план запроса

`06_performance.sql` выбирает позиции заказов по `product_id` дважды: с индексом `order_items_product_idx` и без него (индекс удаляется внутри транзакции, потом `ROLLBACK`). С индексом PostgreSQL использует Bitmap Index Scan, без него читается вся таблица (Seq Scan). Таблица маленькая (около 4,7 тыс. строк), разница во времени незначительна.

## Права доступа

- `bike_app` читает данные, изменяет клиентов и вызывает две процедуры.
- `bike_analyst` только читает, причём из таблицы клиентов видит лишь `customer_id`, город и штат.
