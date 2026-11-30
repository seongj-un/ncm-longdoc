# 처음 배우는 SQL 입문 가이드

## 1. 데이터베이스와 테이블, 그리고 SQL

SQL을 배우기 전에 SQL이 다루는 대상인 데이터베이스부터 엑셀에 빗대어 살펴보겠습니다. 데이터베이스(DB)는 여러 테이블을 모아 둔 저장소로, 시트 여러 장이 들어 있는 엑셀 통합 문서와 비슷합니다. 테이블은 그 안의 시트 한 장이고, 행과 열로 이루어져 있습니다. 행(레코드)은 데이터 한 건으로 시트의 한 줄에 해당하고, 열(컬럼)은 맨 위 머리글에 적힌 항목 하나에 해당합니다. 앞으로는 "행", "열"이라고만 쓰겠습니다.

### 하루마켓의 세 테이블

이 가이드는 가상의 쇼핑몰 "하루마켓" 데이터로 모든 예제를 진행합니다. 테이블은 세 개입니다.

customers(고객)

| customer_id | name | city | joined_at |
|---|---|---|---|
| 1 | 김민지 | 서울 | 2024-01-15 |
| 2 | 이준호 | 부산 | 2024-03-02 |
| 3 | 박서연 | 서울 | 2024-05-20 |
| 4 | 최도윤 | 대구 | 2024-07-11 |
| 5 | 정하은 | NULL | 2024-09-30 |

products(상품)

| product_id | name | category | price |
|---|---|---|---|
| 101 | 무선 마우스 | 전자기기 | 25000 |
| 102 | 텀블러 | 생활용품 | 18000 |
| 103 | 노트 3권 세트 | 문구 | 9000 |
| 104 | 블루투스 이어폰 | 전자기기 | 89000 |
| 105 | 머그컵 | 생활용품 | 12000 |

orders(주문)

| order_id | customer_id | product_id | quantity | order_date |
|---|---|---|---|---|
| 1001 | 1 | 101 | 1 | 2024-10-01 |
| 1002 | 1 | 103 | 2 | 2024-10-03 |
| 1003 | 2 | 104 | 1 | 2024-10-05 |
| 1004 | 3 | 102 | 2 | 2024-10-08 |
| 1005 | 3 | 105 | 1 | 2024-10-08 |
| 1006 | 2 | 101 | 1 | 2024-10-12 |
| 1007 | 4 | 103 | 3 | 2024-10-15 |

orders는 한 행이 주문 한 건이고, 주문 한 건에는 상품이 하나만 들어갑니다. 주문 금액을 담은 열은 따로 없으며, 상품 가격(price)과 수량(quantity)을 곱해 구합니다. 정하은의 city에 적힌 NULL은 값이 비어 있다는 뜻입니다.

### 기본 키와 외래 키

customer_id, product_id, order_id처럼 행 하나를 콕 집어 가리키는 열을 기본 키라고 합니다. 엑셀에서 겹치지 않게 매겨 둔 일련번호 열을 떠올리면 됩니다. 이름은 같은 사람이 있을 수 있지만 customer_id 1번은 김민지 한 명뿐입니다.

orders의 customer_id와 product_id는 다른 테이블의 기본 키를 가리킵니다. 이런 열을 외래 키라고 합니다. 주문 1001번의 customer_id가 1이면 customers에서 1번인 김민지의 주문입니다. 주문마다 고객 이름과 도시를 반복해 적지 않고 번호만 적어 두는 방식입니다. 이렇게 키로 이어진 테이블을 실제로 연결해 조회하는 방법은 6장에서 다룹니다.

### SQL은 무엇이고 왜 배우나

SQL은 데이터베이스에 일을 시키는 언어이고, SQL로 쓴 명령문 하나를 쿼리라고 합니다. 엑셀에서 필터, 정렬, 피벗 테이블로 하던 일을 쿼리 한 문장으로 처리합니다. 엑셀로 열기 버거운 양의 데이터도, 여러 테이블을 오가야 답이 나오는 질문도 쿼리로 다룰 수 있고, 같은 쿼리를 다시 실행하면 매번 같은 기준으로 결과를 얻습니다. SQL은 여러 데이터베이스 제품에서 거의 같은 문법으로 쓰입니다. 이 가이드는 SQLite, MySQL, PostgreSQL에서 모두 돌아가는 표준에 가까운 문법만 씁니다.

이제 다음 장에서 첫 쿼리를 직접 써 보겠습니다.

## 2. SELECT로 데이터 꺼내 보기

이제 하루마켓 데이터베이스에 첫 쿼리를 보내 보겠습니다. 데이터를 꺼낼 때는 `SELECT 열 FROM 테이블;` 형태를 씁니다. FROM은 어느 테이블에서 가져올지, SELECT는 그중 어떤 열을 보여 줄지 정합니다.

```sql
SELECT name, price FROM products;
```

products 테이블에서 상품 이름과 가격 두 열만 꺼냅니다. 결과는 5행입니다.

| name | price |
|---|---|
| 무선 마우스 | 25000 |
| 텀블러 | 18000 |
| 노트 3권 세트 | 9000 |
| 블루투스 이어폰 | 89000 |
| 머그컵 | 12000 |

모든 열을 한꺼번에 보려면 열 이름 대신 `*`를 씁니다.

```sql
SELECT * FROM products;
```

products의 네 열이 모두 나옵니다. 처음 보는 테이블의 구조를 살필 때 편하지만, 열이 많은 업무 테이블에서는 필요한 열만 적는 습관을 들이는 편이 낫습니다. SQL은 키워드의 대소문자를 구분하지 않으며, 이 가이드는 읽기 쉽도록 키워드만 대문자로 씁니다.

### 별칭과 계산식

`AS`로 결과 열에 새 이름(별칭)을 붙이고, 열 값으로 계산한 결과도 함께 꺼내 보겠습니다.

```sql
-- 가격을 두 배로 계산한 열을 double_price라는 이름으로 보여 줌
SELECT name, price, price * 2 AS double_price FROM products;
```

| name | price | double_price |
|---|---|---|
| 무선 마우스 | 25000 | 50000 |
| 텀블러 | 18000 | 36000 |
| 노트 3권 세트 | 9000 | 18000 |
| 블루투스 이어폰 | 89000 | 178000 |
| 머그컵 | 12000 | 24000 |

double_price는 조회 결과에만 나타나고 테이블에 저장되지 않습니다. 별칭도 결과 열 이름만 바꿀 뿐, 테이블의 실제 열 이름은 그대로입니다.

### 중복 없애기와 세미콜론

같은 값이 여러 번 나오는 열에서 종류만 보고 싶으면 `DISTINCT`를 붙입니다.

```sql
SELECT DISTINCT category FROM products;
```

category 값 다섯 개 중 겹치는 것을 하나로 합쳐 전자기기, 생활용품, 문구 세 행이 나옵니다. 행의 순서는 DBMS마다 다를 수 있습니다.

쿼리 끝의 세미콜론(;)은 명령 하나가 끝났다는 표시입니다. 쿼리 하나만 실행할 때는 빠뜨려도 도는 도구가 많지만, 여러 쿼리를 이어 실행할 때는 반드시 필요하므로 늘 붙여 두는 편이 안전합니다.

지금까지는 테이블의 모든 행을 꺼냈습니다. 다음 섹션에서는 WHERE로 조건에 맞는 행만 골라 봅니다.

## 3. WHERE로 원하는 행만 고르기

SELECT가 어떤 열을 볼지 정한다면, WHERE는 어떤 행을 남길지 정합니다. 엑셀에서 필터를 걸어 조건에 맞는 줄만 보는 것과 같습니다. WHERE는 FROM 바로 뒤에 씁니다.

```sql
SELECT name, city FROM customers WHERE city = '서울';
```

city가 서울인 고객만 고르는 쿼리입니다. 결과는 김민지, 박서연 두 행입니다. 서울처럼 문자열 값은 반드시 작은따옴표로 감쌉니다. 날짜도 'YYYY-MM-DD' 문자열로 쓰므로 `order_date >= '2024-10-05'`처럼 작은따옴표로 감쌉니다.

### 비교 연산자와 AND, OR

비교에는 `=`(같음), `<>`(같지 않음, `!=`도 널리 통함), `<`, `>`, `<=`, `>=`를 씁니다. 숫자는 따옴표 없이 씁니다. 조건이 여럿이면 AND(둘 다 만족)와 OR(하나만 만족해도 됨)로 묶습니다.

```sql
SELECT name, price FROM products
WHERE category = '전자기기' AND price < 50000;
```

전자기기 가운데 50000원 미만인 상품을 찾습니다. 결과는 무선 마우스(25000) 한 행입니다.

AND와 OR를 섞을 때는 괄호를 씁니다. SQL은 AND를 OR보다 먼저 계산하기 때문입니다.

```sql
-- 괄호 있음: 생활용품이나 문구 가운데 15000원 미만
SELECT name, price FROM products
WHERE (category = '생활용품' OR category = '문구') AND price < 15000;
```

결과는 노트 3권 세트(9000), 머그컵(12000) 두 행입니다. 괄호를 빼면 `category = '문구' AND price < 15000`이 먼저 묶여서, 생활용품은 가격과 상관없이 모두 나옵니다. 그래서 텀블러(18000)까지 세 행이 나옵니다.

### IN, BETWEEN, LIKE

자주 쓰는 조건은 더 짧게 쓰는 문법이 있습니다.

```sql
SELECT name FROM customers WHERE city IN ('서울', '부산');
```

IN은 괄호 안 값 중 하나와 같으면 고릅니다. 결과는 김민지, 이준호, 박서연입니다.

```sql
SELECT order_id, order_date FROM orders
WHERE order_date BETWEEN '2024-10-05' AND '2024-10-10';
```

BETWEEN은 양 끝을 포함하는 범위입니다. 결과는 주문 1003(10-05), 1004(10-08), 1005(10-08)입니다.

```sql
SELECT name FROM products WHERE name LIKE '%컵';
```

LIKE는 문자열 일부가 맞는 행을 찾습니다. `%`는 "아무 글자 0개 이상"이라는 뜻이므로 `'%컵'`은 "컵으로 끝나는 이름"입니다. 결과는 머그컵입니다. `'%세트%'`라고 쓰면 이름 어딘가에 세트가 들어간 노트 3권 세트가 나옵니다.

### 비어 있는 값 찾기: IS NULL

값이 비어 있는 행은 `IS NULL`로 찾습니다.

```sql
SELECT name FROM customers WHERE city IS NULL;
```

city가 비어 있는 정하은 한 명이 나옵니다. 반대로 `IS NOT NULL`을 쓰면 나머지 네 명이 나옵니다. NULL을 `=`로 비교하면 왜 안 되는지는 9장에서 다룹니다. 고른 행을 원하는 순서로 늘어놓는 방법은 다음 장에서 이어집니다.

## 4. ORDER BY로 정렬하고 LIMIT으로 개수 제한하기

SELECT 결과는 정해진 순서 없이 나옵니다. 지금까지의 예제가 입력한 순서대로 보였더라도 그 순서가 보장되지는 않습니다. 원하는 순서로 보려면 엑셀의 "정렬" 기능처럼 ORDER BY를 붙입니다.

```sql
SELECT name, price
FROM products
ORDER BY price;  -- ASC를 생략하면 오름차순
```

상품을 가격이 낮은 순서로 보여 줍니다. ASC는 오름차순이고 생략하면 기본값으로 ASC가 적용됩니다. 높은 순서로 보고 싶으면 `ORDER BY price DESC`라고 씁니다.

| name | price |
|---|---|
| 노트 3권 세트 | 9000 |
| 머그컵 | 12000 |
| 텀블러 | 18000 |
| 무선 마우스 | 25000 |
| 블루투스 이어폰 | 89000 |

### 여러 열 기준으로 정렬하기

엑셀에서 "기준 추가"를 누르듯, 쉼표로 열을 이어 쓰면 정렬 기준이 여러 개가 됩니다.

```sql
SELECT category, name, price
FROM products
ORDER BY category, price DESC;
```

먼저 category로 정렬하고, 카테고리가 같은 행끼리만 price 내림차순으로 다시 정렬합니다. DESC는 바로 앞의 열 하나(price)에만 붙으므로 category는 오름차순 그대로입니다. 한글의 정렬 순서는 DBMS의 정렬 규칙 설정에 따라 달라질 수 있습니다.

| category | name | price |
|---|---|---|
| 문구 | 노트 3권 세트 | 9000 |
| 생활용품 | 텀블러 | 18000 |
| 생활용품 | 머그컵 | 12000 |
| 전자기기 | 블루투스 이어폰 | 89000 |
| 전자기기 | 무선 마우스 | 25000 |

### WHERE와 함께 쓸 때의 순서

조건으로 행을 고른 뒤 정렬하려면 WHERE 다음에 ORDER BY를 씁니다. 절은 SELECT → FROM → WHERE → ORDER BY → LIMIT 순서로 쓰고, 이 순서를 바꾸면 오류가 납니다.

```sql
SELECT name, price
FROM products
WHERE category = '전자기기'
ORDER BY price DESC;
```

전자기기만 골라 비싼 순서로 보여 줍니다. 결과는 블루투스 이어폰(89000), 무선 마우스(25000) 두 행입니다.

### LIMIT으로 상위 N개만 보기

LIMIT은 결과 중 앞에서부터 정한 개수만 남깁니다. ORDER BY와 함께 쓰면 "가장 비싼 상품 3개" 같은 질문에 답할 수 있습니다.

```sql
SELECT name, price
FROM products
ORDER BY price DESC
LIMIT 3;
```

| name | price |
|---|---|
| 블루투스 이어폰 | 89000 |
| 무선 마우스 | 25000 |
| 텀블러 | 18000 |

ORDER BY 없이 LIMIT만 쓰면 기준 없이 아무 3개가 나오므로, 상위 N개를 뽑을 때는 항상 정렬과 함께 씁니다. LIMIT은 SQLite, MySQL, PostgreSQL에서 동작하지만 SQL Server처럼 TOP이라는 다른 문법을 쓰는 DBMS도 있습니다.

다음 섹션에서는 여러 행을 묶어 합계와 평균을 내는 집계를 배우고, 그 결과를 정렬하는 방법과 절이 실제로 실행되는 순서도 함께 살펴봅니다.

## 5. 집계 함수와 GROUP BY, HAVING

엑셀에서 SUM이나 AVERAGE로 합계와 평균을 내듯, SQL에서는 집계 함수로 여러 행을 값 하나로 줄입니다. 집계 함수는 COUNT(개수), SUM(합계), AVG(평균), MAX(최댓값), MIN(최솟값) 다섯 가지입니다.

```sql
SELECT COUNT(*) AS cnt, SUM(price) AS total, AVG(price) AS avg_price,
       MAX(price) AS max_price, MIN(price) AS min_price
FROM products;
```

products 전체 상품 5개를 하나로 묶어 계산합니다. 결과는 한 행입니다(AVG는 DBMS에 따라 30600.0처럼 소수점이 붙어 나옵니다).

| cnt | total | avg_price | max_price | min_price |
|---|---|---|---|---|
| 5 | 153000 | 30600 | 89000 | 9000 |

`COUNT(*)`는 행 수를 세고, `COUNT(열)`은 그 열에서 NULL이 아닌 값만 셉니다. `SELECT COUNT(*), COUNT(city) FROM customers;`를 실행하면 5와 4가 나옵니다. 정하은의 city가 NULL이기 때문입니다. 다른 집계 함수도 NULL은 빼고 계산합니다.

### GROUP BY로 묶어서 집계하기

GROUP BY는 같은 값을 가진 행끼리 묶고, 묶음마다 집계 함수를 따로 계산합니다.

```sql
SELECT category, COUNT(*) AS cnt, AVG(price) AS avg_price
FROM products
GROUP BY category;
```

카테고리별 상품 수와 평균 가격을 구합니다. 행 순서는 정해져 있지 않습니다.

| category | cnt | avg_price |
|---|---|---|
| 전자기기 | 2 | 57000 |
| 생활용품 | 2 | 15000 |
| 문구 | 1 | 9000 |

orders만으로 고객별 주문 건수와 수량 합계도 구할 수 있습니다. 집계 결과로 정렬할 때는 ORDER BY에 별칭을 그대로 씁니다.

```sql
SELECT customer_id, COUNT(*) AS order_cnt, SUM(quantity) AS total_qty
FROM orders
GROUP BY customer_id
ORDER BY total_qty DESC, customer_id;  -- 수량 합계 큰 순, 같으면 번호 순
```

| customer_id | order_cnt | total_qty |
|---|---|---|
| 1 | 2 | 3 |
| 3 | 2 | 3 |
| 4 | 1 | 3 |
| 2 | 2 | 2 |

정하은(5)은 orders에 행이 없어 결과에 나오지 않습니다. 이 고객까지 함께 보는 방법은 다음 섹션의 JOIN에서 다룹니다. GROUP BY를 쓰면 SELECT에는 묶은 열과 집계 함수만 씁니다.

### WHERE와 HAVING의 차이

WHERE는 묶기 전에 행을 거르고, HAVING은 묶은 뒤 집계 결과로 그룹을 거릅니다.

```sql
SELECT customer_id, COUNT(*) AS order_cnt
FROM orders
WHERE order_date >= '2024-10-05'  -- 묶기 전: 10월 5일 이후 주문만
GROUP BY customer_id
HAVING COUNT(*) >= 2;             -- 묶은 뒤: 2건 이상인 고객만
```

WHERE를 거치면 1003~1007 다섯 건이 남고, 묶으면 2번 2건, 3번 2건, 4번 1건입니다. HAVING이 4번을 걸러 2번과 3번만 남습니다. WHERE 줄을 빼면 1, 2, 3번이 나옵니다.

### 절이 실행되는 순서

쿼리는 SELECT부터 쓰지만, 데이터베이스는 다음 순서로 처리합니다.

FROM → WHERE → GROUP BY → HAVING → SELECT → ORDER BY

LIMIT은 맨 끝에 붙습니다. WHERE는 그룹이 만들어지기 전에 실행되므로 아직 COUNT 같은 집계 값이 없습니다. 그래서 집계 결과로 거를 때는 HAVING을 씁니다. 반대로 ORDER BY는 SELECT 뒤에 실행되므로 SELECT에서 붙인 별칭을 쓸 수 있습니다.

## 6. JOIN으로 여러 테이블 연결하기

orders 테이블에는 고객 이름도 상품 가격도 없고 customer_id, product_id 같은 번호만 있습니다. 이름과 가격을 customers와 products에 한 번씩만 적어 두면 주문마다 같은 정보를 반복해 쓰지 않아도 되고, 가격이 바뀌어도 한 곳만 고치면 됩니다. 대신 "누가 무엇을 얼마에 샀는지" 보려면 테이블을 다시 이어 붙여야 하고, 이때 쓰는 문법이 JOIN입니다.

### INNER JOIN과 테이블 별칭

```sql
SELECT o.order_id, c.name, o.order_date
FROM orders AS o
INNER JOIN customers AS c
  ON o.customer_id = c.customer_id;  -- 두 테이블의 고객 번호가 같은 행끼리 연결
```

`ON` 뒤에 어떤 열끼리 짝을 지을지 적습니다. 주문 7건마다 고객 이름이 붙어 나오는데, 1001번 주문 옆에는 김민지가, 1003번 옆에는 이준호가 나오는 식입니다. INNER JOIN은 양쪽 테이블에 모두 짝이 있는 행만 남깁니다. `orders AS o`처럼 테이블에 짧은 별칭을 붙이면 `o.customer_id`, `c.customer_id`처럼 어느 테이블의 열인지 짧게 밝힐 수 있습니다. customer_id처럼 두 테이블에 같은 이름의 열이 있을 때는 이렇게 테이블을 붙여 써야 합니다.

### 세 테이블 연결하기

products까지 붙이면 주문마다 금액을 계산할 수 있습니다. customers와 products에 모두 name 열이 있으므로 결과 열에 별칭을 붙여 구분합니다.

```sql
SELECT o.order_id,
       c.name AS customer_name,
       p.name AS product_name,
       p.price * o.quantity AS amount  -- 금액 = 가격 × 수량
FROM orders AS o
INNER JOIN customers AS c ON o.customer_id = c.customer_id
INNER JOIN products AS p ON o.product_id = p.product_id;
```

JOIN을 하나 더 이어 쓰면 세 테이블이 한 줄로 연결됩니다. 결과는 다음과 같습니다.

| order_id | customer_name | product_name | amount |
|---|---|---|---|
| 1001 | 김민지 | 무선 마우스 | 25000 |
| 1002 | 김민지 | 노트 3권 세트 | 18000 |
| 1003 | 이준호 | 블루투스 이어폰 | 89000 |
| 1004 | 박서연 | 텀블러 | 36000 |
| 1005 | 박서연 | 머그컵 | 12000 |
| 1006 | 이준호 | 무선 마우스 | 25000 |
| 1007 | 최도윤 | 노트 3권 세트 | 27000 |

### 고객별 구매 금액 합계

5장에서 배운 GROUP BY를 JOIN 뒤에 붙이면 고객별 금액 합계가 나옵니다.

```sql
SELECT c.customer_id, c.name, SUM(p.price * o.quantity) AS total
FROM orders AS o
INNER JOIN customers AS c ON o.customer_id = c.customer_id
INNER JOIN products AS p ON o.product_id = p.product_id
GROUP BY c.customer_id, c.name
ORDER BY total DESC;
```

연결한 행을 고객별로 묶어 금액을 더한 뒤 큰 순서로 정렬합니다. 결과는 이준호 114000, 박서연 48000, 김민지 43000, 최도윤 27000입니다. 주문이 없는 정하은은 INNER JOIN 단계에서 짝이 없어 빠졌습니다.

### LEFT JOIN으로 주문 없는 고객 찾기

LEFT JOIN은 왼쪽 테이블의 행을 모두 남기고, 오른쪽에 짝이 없으면 그 열을 NULL로 채웁니다.

```sql
SELECT c.customer_id, c.name
FROM customers AS c
LEFT JOIN orders AS o ON c.customer_id = o.customer_id
WHERE o.order_id IS NULL;  -- 짝이 없는 고객만
```

customers를 왼쪽에 두었으므로 정하은도 결과에 남고, 정하은 행의 order_id는 NULL이 됩니다. 여기에 3장의 IS NULL 조건을 걸면 결과는 5번 정하은 한 명입니다.

같은 결과를 서브쿼리로 구하는 방법과 둘 중 무엇을 고를지는 다음 장에서 다룹니다.

## 7. 서브쿼리: 쿼리 안의 쿼리

JOIN 말고도 다른 쿼리의 결과를 가져다 쓰는 방법이 하나 더 있습니다. 서브쿼리는 쿼리 안에 괄호로 넣은 또 하나의 SELECT입니다. 안쪽 쿼리가 먼저 계산되고, 바깥 쿼리는 그 결과를 값처럼 가져다 쓴다고 생각하면 됩니다.

### 값 하나를 돌려주는 서브쿼리

```sql
SELECT name, price
FROM products
WHERE price > (SELECT AVG(price) FROM products);  -- 평균 가격보다 비싼 상품
```

괄호 안 쿼리가 평균 가격 30600을 구하고, 바깥 쿼리는 그보다 비싼 상품만 고릅니다. WHERE에는 집계 함수를 바로 쓸 수 없어서 이렇게 서브쿼리로 감쌉니다. 결과는 한 행입니다.

| name | price |
|---|---|
| 블루투스 이어폰 | 89000 |

### 여러 값을 돌려주는 서브쿼리와 IN

```sql
SELECT name
FROM customers
WHERE customer_id IN (SELECT customer_id FROM orders);  -- 한 번이라도 주문한 고객
```

안쪽 쿼리는 orders의 customer_id 목록(1, 1, 2, 3, 3, 2, 4)을 돌려주고, 바깥 쿼리는 그 목록에 든 고객을 고릅니다. 결과는 김민지, 이준호, 박서연, 최도윤입니다. 목록에 같은 번호가 여러 번 있어도 고객은 한 번씩만 나옵니다. `IN`을 `NOT IN`으로 바꾸면 주문이 없는 정하은이 나오며, 앞 섹션의 LEFT JOIN 결과와 같습니다.

### FROM 절 서브쿼리

서브쿼리 결과를 임시 테이블처럼 FROM에 놓을 수도 있습니다. 이런 결과를 파생 테이블이라고 부르며, 반드시 별칭을 붙여야 합니다(MySQL과 PostgreSQL은 별칭이 없으면 오류를 냅니다).

```sql
SELECT t.customer_id, t.order_count
FROM (SELECT customer_id, COUNT(*) AS order_count
      FROM orders
      GROUP BY customer_id) AS t   -- 고객별 주문 건수를 담은 파생 테이블
WHERE t.order_count >= 2;
```

안쪽에서 고객별 주문 건수(1번 2건, 2번 2건, 3번 2건, 4번 1건)를 구하고, 바깥에서 2건 이상인 고객만 고릅니다. 결과는 customer_id 1, 2, 3이고 order_count는 모두 2입니다.

### JOIN과 서브쿼리, 무엇을 쓸까

같은 결과를 두 방법 모두로 얻을 때가 많습니다. 다른 테이블의 열을 결과에 함께 보여야 하면 JOIN이 맞고, 다른 테이블을 조건 판단에만 쓴다면 서브쿼리가 더 읽기 쉽습니다. 둘 다 된다면 읽기 쉬운 쪽을 고르면 됩니다. 서브쿼리가 길어지면 WITH(CTE)로 이름을 붙여 따로 빼 두는 방법도 있습니다. 지금까지는 데이터를 읽기만 했고, 다음 섹션에서는 데이터를 직접 바꿔 봅니다.

## 8. INSERT, UPDATE, DELETE로 데이터 바꾸기

지금까지는 데이터를 읽기만 했습니다. 이번에 배울 세 명령은 테이블 내용을 실제로 바꿉니다. 실습 뒤에는 원래 값으로 되돌려 두기 바랍니다. 다른 섹션의 예제는 모두 원래 공통 데이터를 기준으로 합니다.

### INSERT로 행 추가하기

```sql
INSERT INTO customers (customer_id, name, city, joined_at)
VALUES (6, '한지우', '광주', '2024-11-20');

INSERT INTO orders (order_id, customer_id, product_id, quantity, order_date)
VALUES (1008, 6, 102, 1, '2024-11-20');
```

새 고객 한지우를 넣고, 그 고객이 텀블러 1개를 주문한 행을 추가합니다. 열 목록을 먼저 적고 VALUES의 값을 같은 순서로 맞추면 실수가 줄어듭니다. 문자열과 날짜는 작은따옴표로 감싸고, 값을 비워 두려면 따옴표 없이 NULL이라고 씁니다. 주문의 customer_id는 외래 키라서 고객을 먼저 넣어야 주문이 그 고객을 가리킬 수 있습니다.

### UPDATE로 값 고치기

```sql
UPDATE products SET price = 20000 WHERE product_id = 102;
UPDATE customers SET city = '인천' WHERE customer_id = 5;
```

첫 줄은 텀블러 가격을 20000으로 바꾸고, 둘째 줄은 비어 있던 정하은의 city를 채웁니다. WHERE에 기본 키를 걸면 정확히 한 행만 지목합니다. WHERE를 빠뜨리면 모든 행이 바뀌니 주의합니다(자세한 사례는 9장).

### DELETE로 행 지우기

```sql
SELECT * FROM orders WHERE order_id = 1008;  -- 먼저 대상 확인
DELETE FROM orders WHERE order_id = 1008;    -- 확인한 행만 삭제
```

UPDATE와 DELETE는 되돌리기 어렵습니다. 그래서 같은 WHERE로 SELECT를 먼저 실행해 바뀔 행을 눈으로 확인합니다. 여기서는 방금 추가한 주문 1행이 보이면 그대로 DELETE를 실행합니다.

### 트랜잭션으로 묶기

```sql
BEGIN;
UPDATE products SET price = 20000 WHERE product_id = 102;
ROLLBACK;  -- 취소. 확정하려면 COMMIT;
```

트랜잭션은 여러 변경을 한 묶음으로 처리합니다. BEGIN으로 시작해 COMMIT으로 확정하고, ROLLBACK으로 BEGIN 이전 상태로 되돌립니다. 시작 표기는 DBMS에 따라 `BEGIN TRANSACTION`이나 `START TRANSACTION`일 수 있습니다. 다음 섹션에서는 초보자가 자주 하는 실수를 모아 봅니다.

## 9. 초보자가 자주 하는 실수

SQL 실수는 두 종류로 나뉩니다. 하나는 오류 메시지가 나서 바로 알아차리는 실수이고, 다른 하나는 오류 없이 엉뚱한 결과를 내는 실수입니다. 더 위험한 쪽은 뒤쪽입니다. 결과가 이상하면 아래 여섯 가지를 먼저 확인해 보시기 바랍니다.

### 1) NULL을 =로 비교하기

```sql
SELECT name FROM customers WHERE city = NULL;   -- 틀림: 오류 없이 0행
SELECT name FROM customers WHERE city IS NULL;  -- 고침: 정하은 1행
```

NULL은 어떤 값과도 "같다"고 비교되지 않으므로 `= NULL`은 조건이 한 번도 참이 되지 않습니다. 비어 있는지는 `IS NULL`로, 비어 있지 않은지는 `IS NOT NULL`로 확인합니다.

### 2) 문자열에 따옴표를 빼거나 큰따옴표 쓰기

```sql
SELECT name FROM customers WHERE city = 서울;    -- 틀림: 서울을 열 이름으로 읽어 오류
SELECT name FROM customers WHERE city = '서울';  -- 고침: 김민지, 박서연
```

큰따옴표 `"서울"`은 표준 SQL에서 열이나 테이블 이름을 감싸는 기호입니다. PostgreSQL에서는 오류가 나고, MySQL이나 SQLite에서는 문자열로 통하기도 해서 더 헷갈립니다. 문자열과 날짜는 항상 작은따옴표로 씁니다.

### 3) GROUP BY에 없는 열을 SELECT에 넣기

```sql
-- 틀림: 한 고객 묶음에 product_id가 여러 개라 무엇을 보여 줄지 정할 수 없음
SELECT customer_id, product_id, COUNT(*) FROM orders GROUP BY customer_id;
-- 고침: 일반 열은 GROUP BY에 넣고, 나머지는 집계 함수로 감쌈
SELECT customer_id, COUNT(*) FROM orders GROUP BY customer_id;
```

PostgreSQL은 오류를 내고, MySQL은 설정에 따라 오류를 내며, SQLite는 묶음 안의 값 하나를 골라 보여 줍니다(구체 동작은 확인 필요). 오류가 나지 않아도 그 값은 믿을 수 없습니다.

### 4) WHERE에 집계 함수 쓰기

```sql
SELECT customer_id, COUNT(*) FROM orders
WHERE COUNT(*) >= 2 GROUP BY customer_id;    -- 틀림: 오류
SELECT customer_id, COUNT(*) FROM orders
GROUP BY customer_id HAVING COUNT(*) >= 2;   -- 고침: customer_id 1, 2, 3
```

WHERE는 묶기 전에 행을 거르므로 아직 집계 결과를 모릅니다. 묶은 뒤의 조건은 HAVING에 씁니다. 실행 순서는 5장에서 정리한 표를 다시 보면 됩니다.

### 5) JOIN에서 ON을 빠뜨리거나 열 이름이 겹칠 때

```sql
SELECT * FROM orders, customers;   -- 틀림: 7행 x 5행 = 35행
SELECT o.order_id, c.name
FROM orders o
INNER JOIN customers c ON o.customer_id = c.customer_id;  -- 고침: 7행
```

연결 조건이 없으면 모든 조합이 만들어져 행이 불어납니다. 또 `customer_id`는 orders와 customers에, `name`은 customers와 products에 모두 있어서, 별칭 없이 `SELECT name`이라고 쓰면 어느 테이블의 열인지 몰라 오류가 납니다. `c.name`, `p.name AS product_name`처럼 별칭을 붙입니다.

### 6) UPDATE와 DELETE에서 WHERE 빠뜨리기

```sql
UPDATE products SET price = 20000;                     -- 틀림: 상품 5개 가격이 모두 바뀜
DELETE FROM orders;                                    -- 틀림: 주문 7행이 모두 사라짐
UPDATE products SET price = 20000 WHERE product_id = 102;  -- 고침: 텀블러 1행만
```

이 실수는 오류 없이 실행되므로 가장 큰 사고로 이어집니다. 실행하기 전에 같은 WHERE로 `SELECT`를 먼저 해 대상 행을 확인하고, `BEGIN`으로 트랜잭션을 연 뒤 실행해 잘못되면 `ROLLBACK`할 여지를 남겨 둡니다.

이제 이 실수들을 직접 겪어 보며 손에 익힐 차례입니다. 다음 장에서 실습 환경과 연습 문제를 안내합니다.

## 10. 연습 방법과 다음 단계

SQL은 손으로 직접 쳐 볼 때 가장 빨리 익숙해집니다. 설치 부담이 적은 환경부터 고르면 됩니다. SQLite는 파일 하나가 그대로 데이터베이스가 되는 가벼운 DBMS이고, DB Browser for SQLite는 화면에서 테이블을 보며 쿼리를 실행하는 무료 도구입니다. 설치가 번거롭다면 브라우저에서 바로 쓰는 온라인 SQL 실행기도 있습니다. 어느 환경이든 하루마켓의 `customers`, `products`, `orders` 세 테이블을 만들고 값을 넣어 두면 이 가이드의 예제를 그대로 따라 칠 수 있습니다.

### 혼자 풀어 볼 연습 문제

먼저 풀어 본 뒤 힌트와 결과를 맞춰 보십시오.

1. 서울에 사는 고객의 이름을 조회하십시오. 힌트: `WHERE`. 결과: 김민지, 박서연
2. 생활용품 상품을 가격이 낮은 순으로 보십시오. 힌트: `WHERE`와 `ORDER BY`. 결과: 머그컵(12000), 텀블러(18000)
3. 카테고리별 상품 수를 세어 보십시오. 힌트: `COUNT`와 `GROUP BY`. 결과: 전자기기 2, 생활용품 2, 문구 1
4. 고객 이름별 주문 건수를 구하십시오. 힌트: `orders`와 `customers`를 JOIN한 뒤 `GROUP BY`. 결과: 김민지 2, 이준호 2, 박서연 2, 최도윤 1
5. 평균 가격보다 싼 상품을 찾으십시오. 힌트: `WHERE` 안에 `AVG`를 쓴 서브쿼리. 결과: 평균은 30600원이고, 무선 마우스, 텀블러, 노트 3권 세트, 머그컵이 나옵니다.

### 업무 데이터에 적용할 때의 습관

- 처음에는 조회(`SELECT`)만 합니다.
- 테이블 구조와 열 이름부터 확인하고, `LIMIT`으로 몇 행만 먼저 봅니다.
- 데이터를 바꾸기 전에는 같은 `WHERE`로 `SELECT`를 먼저 해 봅니다.
- 운영 데이터는 권한과 백업을 확인한 뒤 다룹니다.

### 다음에 배울 것

익숙해지면 인덱스(조회를 빠르게 하는 장치), 뷰(자주 쓰는 쿼리를 저장해 테이블처럼 쓰는 기능), 윈도 함수(행을 묶지 않고 순위나 누적 합계를 계산하는 함수)를 살펴보십시오.

여기까지 따라오신 여러분, 수고 많으셨습니다. 오늘 배운 쿼리 하나를 내일 업무 데이터에 써 보는 것으로 다음 걸음을 시작해 보십시오.

