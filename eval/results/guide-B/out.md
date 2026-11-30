# 처음 배우는 SQL 입문 가이드

## 데이터베이스와 테이블, 그리고 SQL

데이터베이스는 여러 테이블을 모아 둔 저장소입니다. 엑셀에 빗대면 파일 하나가 데이터베이스(DB)이고, 그 안의 시트 하나하나가 테이블입니다. 테이블의 가로 한 줄을 행이라 하고, 세로 한 칸을 열이라고 합니다. 고객 테이블이라면 고객 한 명이 행 하나가 되고, 이름이나 사는 도시가 각각 열이 됩니다.

테이블에는 행을 하나로 구별하는 열이 있는데, 이 열을 기본 키(PK)라고 합니다. 동명이인이 있어도 고객 번호가 다르면 다른 사람으로 구별하는 것과 같습니다. 외래 키는 다른 테이블의 기본 키를 가리키는 열입니다. 주문 시트에 고객 이름 대신 고객 번호만 적어 두고, 누구인지 알고 싶을 때 고객 시트에서 그 번호를 찾아보는 방식이라고 생각하면 됩니다.

SQL은 데이터베이스에 데이터를 묻고 고치는 언어이고, SQL로 쓴 명령문 한 개를 쿼리라고 부릅니다. 엑셀에서 필터를 걸고, 정렬하고, 피벗 테이블을 만들던 일을 마우스 대신 글로 적은 명령으로 처리한다고 보면 됩니다. 명령이 글로 남기 때문에 같은 작업을 언제든 그대로 다시 실행하고, 동료에게 그대로 건넬 수 있습니다. 개발자에게 부탁하지 않아도 필요한 데이터를 직접 조회하고 집계하게 된다는 점이 비전공 직장인이 SQL을 배우는 가장 큰 이유입니다.

### 이 가이드의 예제 데이터: 하루마켓

가이드 전체에서 가상의 쇼핑몰 "하루마켓"의 테이블 세 개를 씁니다. 전체 내용은 여기서만 보여 드리니, 뒤에서 결과를 맞춰 볼 때 이곳으로 돌아오면 됩니다.

`customers`(고객)의 기본 키는 `customer_id`입니다.

| customer_id | name | city | joined_at |
|---|---|---|---|
| 1 | 김민지 | 서울 | 2024-01-15 |
| 2 | 이준호 | 부산 | 2024-03-02 |
| 3 | 박서연 | 서울 | 2024-05-20 |
| 4 | 최도윤 | 대전 | 2024-07-11 |
| 5 | 정하은 | 부산 | 2024-09-03 |

`products`(상품)의 기본 키는 `product_id`입니다.

| product_id | name | category | price |
|---|---|---|---|
| 101 | 무선 이어폰 | 전자기기 | 89000 |
| 102 | 텀블러 | 생활용품 | 15000 |
| 103 | 노트 세트 | 문구 | 8000 |
| 104 | 블루투스 스피커 | 전자기기 | 120000 |
| 105 | 머그컵 | 생활용품 | 12000 |

`orders`(주문)의 기본 키는 `order_id`이고, 주문 한 건에 상품 한 종류가 들어갑니다.

| order_id | customer_id | product_id | quantity | order_date |
|---|---|---|---|---|
| 1001 | 1 | 101 | 1 | 2025-01-05 |
| 1002 | 1 | 103 | 3 | 2025-01-05 |
| 1003 | 2 | 102 | 2 | 2025-01-12 |
| 1004 | 3 | 104 | 1 | 2025-02-01 |
| 1005 | 3 | 102 | 1 | 2025-02-03 |
| 1006 | 4 | 103 | 5 | 2025-02-10 |
| 1007 | 2 | 101 | 1 | 2025-02-15 |

`orders`에는 고객 이름도 상품 이름도 없습니다. 대신 `orders.customer_id`는 `customers`의 `customer_id`를, `orders.product_id`는 `products`의 `product_id`를 가리키는 외래 키입니다. 예를 들어 주문 1001은 고객 1번 김민지가 상품 101번 무선 이어폰을 1개 산 기록입니다. 세 테이블을 이렇게 이어 읽는 방법은 JOIN을 다루는 섹션에서 쿼리로 배웁니다.

앞으로 SELECT로 데이터를 꺼내는 법부터 시작해 WHERE로 조건 걸기, 정렬, 집계, JOIN, 서브쿼리, 데이터 추가·수정·삭제를 차례로 익힙니다. 마지막에는 초보자가 자주 하는 실수를 짚고, SQLite로 실습 환경을 만들어 혼자 연습하는 방법을 안내합니다.

## SELECT로 데이터 꺼내 보기

이제 하루마켓 데이터에 첫 쿼리를 보내 보겠습니다. SELECT 문은 "어느 테이블(FROM)에서 어떤 열(SELECT)을 꺼낼지"를 적는 문장입니다. 엑셀 시트에서 필요한 열만 골라 보는 일과 같습니다.

```sql
-- customers 테이블에서 이름과 도시 열만 꺼냅니다
SELECT name, city FROM customers;
```

고른 열이 쉼표 순서대로 나옵니다. 앞의 몇 행만 보면 다음과 같습니다.

| name | city |
|---|---|
| 김민지 | 서울 |
| 이준호 | 부산 |
| 박서연 | 서울 |

열 이름 대신 `*`를 쓰면 모든 열을 가져옵니다(`SELECT * FROM customers;`). 테이블을 처음 훑어볼 때는 편하지만, 실제 작업에서는 필요한 열만 적어야 결과가 읽기 쉽습니다.

```sql
-- AS로 결과의 열 이름을 바꾸고, 가격을 두 배로 계산합니다
SELECT name AS product_name, price, price * 2 AS two_price FROM products;
```

AS 뒤의 이름은 결과에 보이는 열 이름만 바꾸고, 테이블 자체는 그대로 둡니다. SELECT 안에서는 `+`, `-`, `*`, `/`로 계산한 값을 새 열처럼 보여 줄 수 있으며, 이런 계산 열에는 AS로 이름을 붙여 두면 알아보기 좋습니다. 첫 행은 무선 이어폰, 89000, 178000으로 나옵니다. 주문 금액을 구하는 `price * quantity`는 두 열이 서로 다른 테이블에 있어서 뒤에 나오는 JOIN을 다루는 섹션에서 다룹니다. 테이블 별칭도 그때 함께 나옵니다.

```sql
-- 고객이 사는 도시를 중복 없이 꺼냅니다
SELECT DISTINCT city FROM customers;
```

customers의 다섯 행 가운데 서울과 부산이 두 번씩 나오지만, DISTINCT가 중복을 지워 서울, 부산, 대전 세 행만 남습니다. 결과의 순서는 정해져 있지 않으며, 순서를 정하는 법은 ORDER BY로 정렬하는 섹션에서 배웁니다. 다음 섹션에서는 조건에 맞는 행만 골라내는 WHERE를 다룹니다.

## WHERE로 원하는 행만 고르기

이제 꺼낸 행 가운데 조건에 맞는 것만 남겨 보겠습니다. 엑셀에서 필터를 걸어 "서울"인 행만 보이게 하는 일을 SQL에서는 WHERE 절이 맡습니다. WHERE는 FROM 뒤에 오고, 조건이 참인 행만 결과에 남깁니다.

### 비교 연산자와 작은따옴표

조건에는 비교 연산자 여섯 개를 씁니다. `=`(같음), `<>`(같지 않음), `>`(큼), `<`(작음), `>=`(크거나 같음), `<=`(작거나 같음)입니다. SQLite는 `!=`도 받아 주지만, 이 가이드는 `<>`로 통일합니다.

```sql
-- 서울에 사는 고객만 고르기
SELECT name, city FROM customers WHERE city = '서울';

-- 가격이 50000원 이상인 상품 고르기
SELECT name, price FROM products WHERE price >= 50000;
```

첫 번째 쿼리는 김민지, 박서연 두 행을 돌려줍니다. `city <> '서울'`로 바꾸면 이준호, 최도윤, 정하은이 나옵니다. 두 번째 쿼리의 결과는 다음과 같습니다.

| name | price |
|---|---|
| 무선 이어폰 | 89000 |
| 블루투스 스피커 | 120000 |

문자열과 날짜는 `'서울'`, `'2025-02-01'`처럼 작은따옴표로 감싸고, 숫자는 따옴표 없이 씁니다. 하루마켓의 날짜는 `'YYYY-MM-DD'` 형식 문자열로 저장되어 있어서, 크기 비교를 해도 날짜 순서와 똑같이 동작합니다.

### AND, OR와 괄호

조건 여러 개는 AND(모두 참)와 OR(하나라도 참)로 묶습니다. 둘을 섞을 때는 괄호를 꼭 씁니다.

```sql
-- 서울 또는 부산 고객 중 2024-05-01 이후 가입한 사람
SELECT name, city, joined_at FROM customers
WHERE (city = '서울' OR city = '부산') AND joined_at >= '2024-05-01';
```

결과는 박서연(서울, 2024-05-20)과 정하은(부산, 2024-09-03) 두 명입니다. 괄호를 빼면 SQL은 AND를 먼저 묶어서 `city = '서울' OR (city = '부산' AND joined_at >= '2024-05-01')`로 읽습니다. 그러면 가입일과 상관없이 서울 고객이 모두 들어가 김민지, 박서연, 정하은 세 명이 나옵니다. 괄호 하나로 결과가 달라지므로, AND와 OR를 함께 쓸 때는 의도한 묶음을 괄호로 드러내 두는 편이 안전합니다.

### IN, BETWEEN, LIKE

자주 쓰는 조건은 더 짧게 적는 문법이 있습니다.

```sql
-- IN: 목록 안의 값 중 하나와 같으면 참
SELECT customer_id, name FROM customers WHERE city IN ('서울', '부산');

-- BETWEEN: 양 끝 값을 포함한 범위
SELECT name, price FROM products WHERE price BETWEEN 10000 AND 20000;
SELECT order_id, order_date FROM orders
WHERE order_date BETWEEN '2025-02-01' AND '2025-02-10';

-- LIKE: 글자 일부로 찾기
SELECT name FROM products WHERE name LIKE '%스피커%';
```

IN 쿼리는 `city = '서울' OR city = '부산'`과 뜻이 같고, customer_id 1, 2, 3, 5 네 행을 돌려줍니다. 가격 BETWEEN은 텀블러(15000)와 머그컵(12000)을 고릅니다. 날짜 BETWEEN은 양 끝 날짜도 포함하므로 결과가 다음과 같습니다.

| order_id | order_date |
|---|---|
| 1004 | 2025-02-01 |
| 1005 | 2025-02-03 |
| 1006 | 2025-02-10 |

LIKE의 `%`는 "글자 0개 이상"을 뜻합니다. `'%스피커%'`는 이름 어딘가에 "스피커"가 들어간 블루투스 스피커를 찾고, customers에서 `name LIKE '김%'`라고 쓰면 "김"으로 시작하는 김민지가 나옵니다.

### IS NULL

값이 비어 있는 행은 `=`가 아니라 IS NULL로 고르고, 비어 있지 않은 행은 IS NOT NULL로 고릅니다.

```sql
-- 도시가 비어 있는 고객 찾기
SELECT name FROM customers WHERE city IS NULL;
```

하루마켓 데이터에는 NULL이 없으므로 이 쿼리의 결과는 0행입니다. `= NULL`이 왜 통하지 않는지는 뒤의 '초보자가 자주 하는 실수' 섹션에서 다룹니다.

이렇게 고른 행을 원하는 순서로 늘어놓고 위에서 몇 개만 자르는 방법은 다음 섹션에서 이어 보겠습니다.

## ORDER BY로 정렬하고 LIMIT로 개수 자르기

WHERE로 고른 행이 어떤 순서로 나올지는 따로 정해 두지 않으면 보장되지 않습니다. 엑셀에서 "정렬" 버튼을 누르듯, 원하는 순서가 있으면 ORDER BY로 직접 지정해야 합니다.

```sql
-- 상품을 가격이 싼 순서로 정렬
SELECT name, price
FROM products
ORDER BY price;
```

ORDER BY 뒤에 기준 열을 적으면 오름차순(ASC)으로 정렬합니다. ASC가 기본값이라 생략해도 됩니다. 결과는 노트 세트(8000)부터 블루투스 스피커(120000)까지 가격이 낮은 순서로 나옵니다. 거꾸로 비싼 순서로 보고 싶다면 `ORDER BY price DESC;`처럼 열 이름 뒤에 DESC를 붙입니다.

### 여러 열로 정렬하기

```sql
-- 카테고리 가나다순, 같은 카테고리 안에서는 비싼 순
SELECT name, category, price
FROM products
ORDER BY category, price DESC;
```

| name | category | price |
|---|---|---|
| 노트 세트 | 문구 | 8000 |
| 텀블러 | 생활용품 | 15000 |
| 머그컵 | 생활용품 | 12000 |
| 블루투스 스피커 | 전자기기 | 120000 |
| 무선 이어폰 | 전자기기 | 89000 |

첫째 기준인 category로 먼저 정렬하고, category 값이 같은 행끼리만 둘째 기준인 price로 다시 정렬합니다. ASC와 DESC는 열마다 따로 붙이며, 여기서 DESC는 바로 앞의 price에만 적용됩니다.

### LIMIT로 상위 N개만 보기

```sql
-- 가장 비싼 상품 3개
SELECT name, price
FROM products
ORDER BY price DESC
LIMIT 3;
```

| name | price |
|---|---|
| 블루투스 스피커 | 120000 |
| 무선 이어폰 | 89000 |
| 텀블러 | 15000 |

LIMIT는 정렬이 끝난 결과에서 위에서부터 N개를 자릅니다. 그래서 "가장 ~한 N개"를 구할 때는 ORDER BY와 LIMIT를 함께 씁니다. 다른 데이터베이스에서는 LIMIT 대신 TOP이나 FETCH FIRST를 쓰기도 합니다.

### WHERE와 함께 쓸 때 절의 순서

```sql
-- 서울 고객을 최근 가입 순으로
SELECT name, joined_at
FROM customers
WHERE city = '서울'
ORDER BY joined_at DESC;
```

| name | joined_at |
|---|---|
| 박서연 | 2024-05-20 |
| 김민지 | 2024-01-15 |

날짜가 'YYYY-MM-DD' 형식이라 문자 순서로 정렬해도 날짜 순서와 같습니다. 절은 SELECT-FROM-WHERE-ORDER BY-LIMIT 순서로 적어야 하며, 순서를 바꾸면 오류가 납니다. 다음 섹션에서는 행을 그룹으로 묶어 합계나 평균을 내는 방법을 배웁니다.

## 집계 함수와 GROUP BY로 요약하기

지금까지는 행을 골라 그대로 보여 주었습니다. 이번에는 여러 행을 숫자 하나로 줄여 "모두 몇 건인가", "평균은 얼마인가"에 답해 보겠습니다. 이런 일을 하는 함수를 집계 함수라고 부르며, 엑셀의 COUNT, SUM, AVERAGE 함수와 비슷합니다.

- COUNT: 개수
- SUM: 합
- AVG: 평균
- MIN: 최솟값
- MAX: 최댓값

```sql
-- 전체 주문 건수와 총 판매 수량
SELECT COUNT(*) AS order_count, SUM(quantity) AS total_qty FROM orders;

-- 상품 가격의 평균, 최저, 최고
SELECT AVG(price) AS avg_price, MIN(price) AS min_price, MAX(price) AS max_price FROM products;
```

첫 쿼리는 orders의 행 7개를 세고 quantity를 모두 더해 order_count 7, total_qty 14를 돌려줍니다. 둘째 쿼리의 결과는 평균 48800, 최저 8000, 최고 120000입니다. `COUNT(*)`는 행 수를 세고, `COUNT(열)`은 그 열에서 NULL이 아닌 값만 셉니다.

### GROUP BY로 묶어서 집계하기

엑셀 피벗 테이블에서 "행 레이블"에 상품을 놓고 "값"에 수량 합계를 놓아 본 적이 있다면 GROUP BY도 금방 익힙니다. 같은 값을 가진 행끼리 묶은 뒤 묶음마다 집계 함수를 계산합니다.

```sql
-- 상품별 판매 수량
SELECT product_id, SUM(quantity) AS total_qty
FROM orders
GROUP BY product_id;
```

| product_id | total_qty |
|---|---|
| 101 | 2 |
| 102 | 3 |
| 103 | 8 |
| 104 | 1 |

product_id가 같은 행끼리 묶어 quantity를 더했습니다. 머그컵(105)은 주문이 없어 묶을 행이 없으므로 결과에 나오지 않습니다. 같은 방식으로 `GROUP BY customer_id`에 `COUNT(*)`를 쓰면 고객별 주문 건수(1, 2, 3번 고객 각 2건, 4번 고객 1건)가 나옵니다. 주문이 없는 정하은을 이름과 함께 0건으로 보려면 다음 섹션에서 배우는 JOIN이 필요합니다.

```sql
-- 카테고리별 상품 수와 평균 가격
SELECT category, COUNT(*) AS product_count, AVG(price) AS avg_price
FROM products
GROUP BY category
ORDER BY category;
```

| category | product_count | avg_price |
|---|---|---|
| 문구 | 1 | 8000 |
| 생활용품 | 2 | 13500 |
| 전자기기 | 2 | 104500 |

집계 결과에도 AS로 이름을 붙이고 ORDER BY로 정렬합니다. 원칙적으로 SELECT에는 GROUP BY에 쓴 열과 집계 함수만 넣습니다. 이 원칙을 어겼을 때 생기는 문제는 뒤의 '초보자가 자주 하는 실수' 섹션에서 살펴봅니다.

### HAVING으로 그룹에 조건 걸기

"주문이 2건 이상인 고객"처럼 집계한 값에 조건을 걸 때는 HAVING을 씁니다.

```sql
-- 주문이 2건 이상인 고객
SELECT customer_id, COUNT(*) AS order_count
FROM orders
GROUP BY customer_id
HAVING COUNT(*) >= 2;
```

결과는 customer_id 1, 2, 3이며 모두 2건입니다. 1건뿐인 4번 고객은 빠집니다.

### WHERE와 HAVING의 차이

WHERE는 묶기 전의 행을 거르고, HAVING은 묶은 뒤의 그룹을 거릅니다. WHERE가 실행될 때는 아직 그룹이 없으므로 WHERE에는 집계 함수를 쓰지 못합니다.

```sql
-- 2월 주문만 남긴 뒤 고객별 건수 세기
SELECT customer_id, COUNT(*) AS order_count
FROM orders
WHERE order_date >= '2025-02-01'   -- 묶기 전에 행을 거름
GROUP BY customer_id;
```

| customer_id | order_count |
|---|---|
| 2 | 1 |
| 3 | 2 |
| 4 | 1 |

1월 주문이 먼저 빠지므로 김민지(1번)는 아예 나오지 않고, 이준호(2번)는 1건만 셉니다. 여기에 `HAVING COUNT(*) >= 2`를 덧붙이면 3번 고객만 남습니다. 절은 SELECT - FROM - WHERE - GROUP BY - HAVING - ORDER BY - LIMIT 순서로 씁니다.

지금까지의 집계는 테이블 하나 안에서만 했습니다. 고객 이름별 주문 금액처럼 여러 테이블에 흩어진 정보를 함께 묶는 방법은 다음 섹션의 JOIN에서 다룹니다.

## JOIN으로 테이블 연결하기

orders 테이블만 보면 customer_id와 product_id 같은 숫자뿐이어서 누가 무엇을 샀는지 바로 알 수 없습니다. 그래도 테이블을 나눠 두는 데는 이유가 있습니다. 고객 이름과 상품 가격을 주문마다 되풀이해 적으면, 가격이 바뀔 때 여러 행을 모두 고쳐야 하고 한 곳만 빠뜨려도 값이 서로 어긋납니다. 정보를 한 곳에만 두고 필요할 때 끌어오는 편이 안전합니다. 엑셀에서 VLOOKUP으로 다른 시트의 값을 가져오는 일을 SQL에서는 JOIN이 맡습니다.

### INNER JOIN과 테이블 별칭

```sql
-- 주문마다 고객 이름, 상품 이름, 금액을 함께 보기
SELECT o.order_id, c.name AS customer, p.name AS product,
       p.price, o.quantity, p.price * o.quantity AS amount
FROM orders AS o
INNER JOIN customers AS c ON o.customer_id = c.customer_id  -- 외래 키 = 기본 키
INNER JOIN products AS p ON o.product_id = p.product_id;
```

`ON` 뒤에는 어떤 열끼리 짝을 지을지 적습니다. orders의 외래 키와 상대 테이블의 기본 키를 짝짓습니다. `o`, `c`, `p`는 테이블 별칭이고, `c.name`처럼 "테이블.열"로 쓰는 이유는 customers와 products에 모두 name 열이 있기 때문입니다. 결과는 7행이며 앞의 세 행은 다음과 같습니다.

| order_id | customer | product | price | quantity | amount |
|---|---|---|---|---|---|
| 1001 | 김민지 | 무선 이어폰 | 89000 | 1 | 89000 |
| 1002 | 김민지 | 노트 세트 | 8000 | 3 | 24000 |
| 1003 | 이준호 | 텀블러 | 15000 | 2 | 30000 |

INNER JOIN은 양쪽에 짝이 있는 행만 남깁니다. 주문이 없는 정하은은 이 결과 어디에도 나오지 않습니다.

### LEFT JOIN과 JOIN + GROUP BY

```sql
-- 고객별 주문 건수와 주문 금액 합 (주문 없는 고객 포함)
SELECT c.name, COUNT(o.order_id) AS orders,
       COALESCE(SUM(p.price * o.quantity), 0) AS total
FROM customers AS c
LEFT JOIN orders AS o ON c.customer_id = o.customer_id
LEFT JOIN products AS p ON o.product_id = p.product_id
GROUP BY c.customer_id, c.name
ORDER BY c.customer_id;
```

LEFT JOIN은 왼쪽 테이블(customers)의 행을 모두 남기고, 짝이 없으면 오른쪽 열을 NULL로 채웁니다. 그래서 테이블을 쓰는 순서가 결과를 바꿉니다. 정하은의 SUM은 NULL로 나오므로 `COALESCE`로 0을 대신 보여 주고, `COUNT(o.order_id)`는 NULL을 세지 않아 0이 됩니다.

| name | orders | total |
|---|---|---|
| 김민지 | 2 | 113000 |
| 이준호 | 2 | 119000 |
| 박서연 | 2 | 135000 |
| 최도윤 | 1 | 40000 |
| 정하은 | 0 | 0 |

절은 SELECT-FROM-JOIN-ON-WHERE-GROUP BY-ORDER BY 순서로 씁니다. 다른 DB에는 RIGHT JOIN과 FULL OUTER JOIN도 있으며, SQLite에서 쓸 수 있는지는 버전에 따라 다르므로 확인이 필요합니다. 다음 섹션에서는 JOIN 대신 쿼리 안에 쿼리를 넣어 푸는 방법을 배웁니다.

## 서브쿼리: 쿼리 안의 쿼리

JOIN 말고도 다른 테이블이나 다른 계산 결과를 빌려 오는 방법이 하나 더 있습니다. 쿼리 안에 괄호로 넣은 또 하나의 쿼리, 곧 서브쿼리입니다. 괄호 안 쿼리가 먼저 실행되고, 바깥 쿼리는 그 결과를 받아 씁니다. 엑셀에서 다른 셀에 먼저 평균을 계산해 두고 수식이 그 셀을 참조하는 것과 같은 감각입니다.

```sql
-- 평균 가격보다 비싼 상품 찾기
SELECT name, price
FROM products
WHERE price > (SELECT AVG(price) FROM products);  -- 괄호 안이 먼저 실행되어 48800이 됩니다
```

괄호 안 쿼리가 평균 가격 48800을 돌려주면, 바깥 쿼리는 `WHERE price > 48800`을 쓴 것처럼 동작합니다. 평균값을 손으로 적어 넣지 않았으므로 가격이 바뀌어도 쿼리를 고칠 필요가 없습니다.

| name | price |
|---|---|
| 무선 이어폰 | 89000 |
| 블루투스 스피커 | 120000 |

`>`나 `=` 같은 비교 연산자와 함께 쓰는 서브쿼리는 값을 하나만 돌려줘야 합니다. 여러 값을 돌려주는 서브쿼리는 IN과 짝을 짓습니다.

```sql
-- 서울 고객의 주문
SELECT order_id, customer_id
FROM orders
WHERE customer_id IN (SELECT customer_id FROM customers WHERE city = '서울');

-- 한 번도 주문되지 않은 상품
SELECT product_id, name
FROM products
WHERE product_id NOT IN (SELECT product_id FROM orders);
```

첫 번째 쿼리에서 서브쿼리는 서울 고객 번호 1과 3을 돌려주고, 바깥 쿼리는 주문 1001, 1002, 1004, 1005 네 행을 보여 줍니다. 두 번째 쿼리는 orders에 한 번도 나오지 않은 상품을 고르므로 결과는 머그컵 한 행입니다.

| product_id | name |
|---|---|
| 105 | 머그컵 |

서브쿼리는 FROM 절에도 넣을 수 있습니다. 이때 서브쿼리 결과는 임시 테이블처럼 쓰이고, 반드시 별칭을 붙입니다.

```sql
-- 고객별 주문 건수를 먼저 구한 뒤, 2건 이상인 고객만 고르기
SELECT customer_id, order_count
FROM (SELECT customer_id, COUNT(*) AS order_count
      FROM orders
      GROUP BY customer_id) AS t
WHERE order_count >= 2;
```

안쪽 쿼리가 고객 1, 2, 3은 2건, 고객 4는 1건이라는 결과를 만들고, 바깥 쿼리는 그중 고객 1, 2, 3을 고릅니다. 같은 서브쿼리를 앞에 빼 두고 이름을 붙이는 WITH(CTE) 문법도 있다는 것만 알아 두면 됩니다.

JOIN과 서브쿼리 중 무엇을 쓸지는 결과에 무엇을 보여 줄지로 정합니다. 여러 테이블의 열을 한 결과에 함께 보여 줘야 하면 JOIN을 씁니다. 다른 테이블은 조건을 거르는 데만 쓴다면 서브쿼리가 더 읽기 쉽습니다. 서울 고객의 주문도 customers와 JOIN해 풀 수 있지만, 고객 이름이 필요 없다면 서브쿼리 쪽이 의도가 더 잘 드러납니다.

지금까지는 데이터를 읽기만 했으니, 다음 섹션에서는 데이터를 넣고 고치고 지우는 쿼리를 다룹니다.

## 데이터 추가, 수정, 삭제 (INSERT, UPDATE, DELETE)

이번에는 데이터를 바꾸는 쿼리 세 가지를 써 보겠습니다. 여기서 바꾸는 내용은 연습용이며, 앞 섹션의 예제와 결과는 모두 원래 데이터 기준입니다.

### INSERT: 새 행 넣기

```sql
-- 새 고객 한 명 추가
INSERT INTO customers (customer_id, name, city, joined_at)
VALUES (6, '한지우', '인천', '2025-03-01');

-- 한지우의 첫 주문 추가 (텀블러 1개)
INSERT INTO orders (order_id, customer_id, product_id, quantity, order_date)
VALUES (1008, 6, 102, 1, '2025-03-02');
```

테이블 이름 뒤 괄호에 열 목록을 적으면 값이 어느 열에 들어가는지 분명해져 순서를 헷갈리는 실수를 막습니다. customer_id와 order_id는 기본 키이므로 이미 있는 번호(예: 1001)를 다시 넣으면 오류가 납니다. 외래 키인 orders.customer_id와 orders.product_id에는 실제로 있는 고객과 상품 번호를 넣어야 합니다. SQLite는 설정에 따라 이 연결을 검사하지 않기도 하므로 직접 확인하는 편이 안전합니다.

### UPDATE: 값 고치기

```sql
-- 먼저 같은 WHERE로 대상을 확인
SELECT * FROM products WHERE product_id = 102;

-- 텀블러 가격을 16000원으로 변경
UPDATE products SET price = 16000 WHERE product_id = 102;
```

SELECT 결과가 텀블러 한 행인 것을 본 뒤에 UPDATE를 실행합니다. 기본 키로 WHERE를 걸면 정확히 한 행만 고르게 됩니다.

### DELETE: 행 지우기

```sql
-- 주문 1008 취소
DELETE FROM orders WHERE order_id = 1008;
```

UPDATE와 DELETE에서 WHERE를 빠뜨리면 모든 행에 적용됩니다. `UPDATE products SET price = 16000;`은 다섯 상품의 가격을 모두 16000으로 바꾸고, `DELETE FROM orders;`는 주문을 통째로 지웁니다. 바꾸는 쿼리는 되돌리기 어려우므로 실행 전에 같은 WHERE로 SELECT를 돌려 보는 습관을 들이시기 바랍니다.

### 트랜잭션: 확정 전에 되돌릴 기회

```sql
BEGIN;                                    -- 변경 묶음 시작
DELETE FROM orders WHERE customer_id = 6; -- 변경
SELECT * FROM orders;                     -- 결과 확인
ROLLBACK;                                 -- 취소 (맞으면 COMMIT;)
```

BEGIN 뒤의 변경은 COMMIT으로 확정하기 전까지 ROLLBACK으로 취소됩니다. 엑셀에서 저장하기 전에 되돌리기를 누르는 것과 비슷합니다. DB Browser for SQLite의 "변경사항 쓰기/되돌리기" 버튼도 비슷하게 동작합니다(확인 필요).

초보자가 자주 하는 다른 실수들은 다음 섹션에서 모아 봅니다.

## 초보자가 자주 하는 실수

문법을 다 배워도 처음에는 같은 곳에서 자주 걸려 넘어집니다. 실수는 두 종류입니다. 오류 메시지가 나는 실수는 바로 알아챌 수 있지만, 오류 없이 엉뚱한 결과가 나오는 실수는 모르고 지나치기 쉽습니다. 그래서 쿼리를 실행한 뒤에는 결과의 행 수와 값을 눈으로 한 번 확인하는 습관이 필요합니다. 자주 나오는 다섯 가지를 "잘못된 쿼리, 이유, 고친 쿼리" 순서로 보겠습니다.

### 1. NULL을 = 으로 비교하기

```sql
-- 잘못된 쿼리: 결과가 0행
SELECT c.name
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
WHERE o.order_id = NULL;

-- 고친 쿼리: 정하은 한 명이 나옴
SELECT c.name
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
WHERE o.order_id IS NULL;
```

NULL은 "모르는 값"이라서 무엇과 = 으로 비교해도 참이 되지 않습니다. 오류 없이 0행이 나오므로 "주문 없는 고객이 없구나" 하고 잘못 믿기 쉽습니다. NULL은 항상 IS NULL, IS NOT NULL로 확인합니다.

### 2. 문자열 따옴표 빠뜨리기, 큰따옴표 쓰기

```sql
-- 잘못된 쿼리: 서울을 열 이름으로 읽어 오류
SELECT name FROM customers WHERE city = 서울;

-- 고친 쿼리
SELECT name FROM customers WHERE city = '서울';
```

따옴표가 없으면 SQLite는 서울을 열 이름으로 읽고 그런 열이 없다는 오류를 냅니다. 문자열과 날짜는 작은따옴표로 감쌉니다. 표준 SQL에서 큰따옴표는 열과 테이블 이름에 쓰는 기호입니다. SQLite에서는 `"서울"`이 우연히 동작할 때도 있지만 다른 데이터베이스에서는 오류가 나므로 쓰지 않습니다(SQLite 버전별 동작은 확인 필요).

### 3. GROUP BY에 없는 열을 SELECT에 넣기

```sql
-- 잘못된 쿼리: order_date는 그룹마다 하나로 정해지지 않음
SELECT customer_id, order_date, COUNT(*)
FROM orders
GROUP BY customer_id;

-- 고친 쿼리: 집계 함수로 감싸서 뜻을 정함
SELECT customer_id, MIN(order_date) AS first_order, COUNT(*)
FROM orders
GROUP BY customer_id;
```

이준호처럼 주문이 두 건이면 order_date도 두 개인데, 첫 쿼리는 그중 무엇을 보여 줄지 정하지 않았습니다. SQLite는 오류 없이 그룹 안의 아무 한 행 값을 보여 주고, PostgreSQL 같은 다른 데이터베이스는 오류를 냅니다. 오류가 나지 않으니 더 위험합니다. 고칠 때는 그 열을 빼거나, MIN·MAX 같은 집계 함수로 감싸거나, GROUP BY에 그 열을 추가합니다.

### 4. JOIN에서 ON 조건 빠뜨리기

```sql
-- 잘못된 쿼리: 7 × 5 = 35행
SELECT o.order_id, c.name
FROM orders o
JOIN customers c;

-- 고친 쿼리: 주문 수와 같은 7행
SELECT o.order_id, c.name
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id;
```

ON이 없으면 SQLite는 주문 7건과 고객 5명을 모두 짝지어 35행을 만듭니다. 김민지가 이준호의 주문을 한 것처럼 보이는 행까지 섞입니다. JOIN 결과의 행 수가 원래 테이블보다 크게 늘었다면 ON 조건부터 의심합니다.

### 5. 같은 이름의 열 때문에 생기는 모호함

```sql
-- 잘못된 쿼리: ambiguous column name 오류
SELECT name, quantity
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
JOIN products p ON o.product_id = p.product_id;

-- 고친 쿼리: 테이블 별칭으로 어느 name인지 밝힘
SELECT c.name AS customer_name, p.name AS product_name, o.quantity
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
JOIN products p ON o.product_id = p.product_id;
```

customers와 products 둘 다 name 열이 있어서, 그냥 name이라고 쓰면 데이터베이스가 어느 쪽인지 고르지 못합니다. `c.name`, `p.name`처럼 별칭을 붙이고, AS로 결과 열 이름도 구분해 두면 결과를 읽기 쉽습니다.

이 밖에 WHERE 없이 UPDATE나 DELETE를 실행하는 실수는 앞 섹션의 경고를 다시 떠올리면 됩니다. 다음 섹션에서 실습 환경을 만든 뒤 여기 나온 잘못된 쿼리를 직접 실행해 결과를 비교해 보면 오래 기억에 남습니다.

## 연습 방법과 다음 단계

이제 배운 문법을 직접 손으로 쳐 볼 차례입니다. 실습 환경은 두 가지 중 하나를 고릅니다. 컴퓨터에 프로그램을 설치해도 된다면 DB Browser for SQLite를 공식 사이트에서 내려받아 설치하고, 새 데이터베이스 파일을 만든 뒤 SQL을 실행하는 탭에 아래 스크립트를 붙여 넣고 실행합니다. 설치가 어렵다면 브라우저에서 바로 쓰는 온라인 SQLite를 열고 같은 스크립트를 붙여 넣습니다(메뉴 이름과 서비스 이름은 도구마다 달라 확인 필요).

```sql
-- 이미 있는 테이블을 지우고 처음 상태로 다시 만듭니다
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS products;

-- 날짜는 SQLite에서 'YYYY-MM-DD' 형태의 문자열(TEXT)로 저장합니다
CREATE TABLE customers (
  customer_id INTEGER PRIMARY KEY,
  name TEXT,
  city TEXT,
  joined_at TEXT
);

CREATE TABLE products (
  product_id INTEGER PRIMARY KEY,
  name TEXT,
  category TEXT,
  price INTEGER
);

CREATE TABLE orders (
  order_id INTEGER PRIMARY KEY,
  customer_id INTEGER REFERENCES customers(customer_id),
  product_id INTEGER REFERENCES products(product_id),
  quantity INTEGER,
  order_date TEXT
);

INSERT INTO customers VALUES
  (1, '김민지', '서울', '2024-01-15'),
  (2, '이준호', '부산', '2024-03-02'),
  (3, '박서연', '서울', '2024-05-20'),
  (4, '최도윤', '대전', '2024-07-11'),
  (5, '정하은', '부산', '2024-09-03');

INSERT INTO products VALUES
  (101, '무선 이어폰', '전자기기', 89000),
  (102, '텀블러', '생활용품', 15000),
  (103, '노트 세트', '문구', 8000),
  (104, '블루투스 스피커', '전자기기', 120000),
  (105, '머그컵', '생활용품', 12000);

INSERT INTO orders VALUES
  (1001, 1, 101, 1, '2025-01-05'),
  (1002, 1, 103, 3, '2025-01-05'),
  (1003, 2, 102, 2, '2025-01-12'),
  (1004, 3, 104, 1, '2025-02-01'),
  (1005, 3, 102, 1, '2025-02-03'),
  (1006, 4, 103, 5, '2025-02-10'),
  (1007, 2, 101, 1, '2025-02-15');
```

맨 앞의 `DROP TABLE IF EXISTS` 덕분에 이 스크립트는 몇 번이고 다시 실행할 수 있습니다. INSERT, UPDATE, DELETE로 데이터를 바꿔 본 뒤에도 스크립트를 한 번 더 실행하면 하루마켓이 원래 상태로 돌아옵니다.

### 연습 문제

쉬운 것부터 차례로 풀어 봅니다. 괄호 안은 주로 쓰는 문법입니다.

1. 전자기기 상품의 이름과 가격을 구하세요(WHERE).
2. 가장 비싼 상품 2개를 구하세요(ORDER BY, LIMIT).
3. 도시별 고객 수를 구하세요(GROUP BY).
4. 2025년 2월의 주문 건수를 구하세요(BETWEEN, COUNT).
5. 고객 이름별 주문 금액 합을 구하세요(JOIN, GROUP BY).
6. 한 번도 주문하지 않은 고객을 구하세요(LEFT JOIN 또는 서브쿼리).

먼저 직접 풀어 본 뒤 아래 정답과 비교합니다.

```sql
-- 1. 무선 이어폰 89000, 블루투스 스피커 120000
SELECT name, price FROM products WHERE category = '전자기기';

-- 2. 블루투스 스피커, 무선 이어폰
SELECT name, price FROM products ORDER BY price DESC LIMIT 2;

-- 3. 서울 2, 부산 2, 대전 1
SELECT city, COUNT(*) AS customer_count FROM customers GROUP BY city;

-- 4. 4건
SELECT COUNT(*) FROM orders
WHERE order_date BETWEEN '2025-02-01' AND '2025-02-28';

-- 5. 김민지 113000, 이준호 119000, 박서연 135000, 최도윤 40000
SELECT c.name, SUM(p.price * o.quantity) AS total
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
JOIN products p ON o.product_id = p.product_id
GROUP BY c.customer_id, c.name;

-- 6. 정하은
SELECT c.name
FROM customers c
LEFT JOIN orders o ON c.customer_id = o.customer_id
WHERE o.order_id IS NULL;
```

답이 다르게 나오면 앞 섹션의 자주 하는 실수부터 다시 확인합니다. 그 실수들을 일부러 재현해 결과가 어떻게 달라지는지 보는 것도 좋은 연습입니다.

### 꾸준히 익히는 요령

업무에서 쓰는 엑셀 파일을 떠올리며 "이 질문을 SQL로 어떻게 물을까"를 직접 만들어 봅니다. 문제를 스스로 만들면 문법이 실제 쓰임과 연결됩니다. 같은 결과를 여러 방식으로 써 보는 습관도 도움이 됩니다. 6번 문제를 `NOT IN` 서브쿼리로 다시 풀어 보고 LEFT JOIN 풀이와 비교해 보세요.

### 다음에 배울 것

- 인덱스: 큰 테이블에서 조회를 빠르게 만드는 장치입니다.
- 뷰: 자주 쓰는 쿼리에 이름을 붙여 테이블처럼 저장해 둡니다.
- 윈도 함수: 행을 그룹으로 합치지 않고 순위나 누적합을 계산합니다.

