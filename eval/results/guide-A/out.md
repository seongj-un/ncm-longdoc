# 처음 시작하는 직장인을 위한 SQL 입문 가이드

## 들어가며

엑셀로 매출을 정리하다가 "행이 너무 많아서 파일이 안 열린다"거나 "개발팀에 데이터를 부탁하고 며칠째 기다리고 있다"는 경험을 해 보셨을 것입니다. SQL은 이런 답답함을 줄여 주는 도구입니다. SQL(Structured Query Language)은 데이터베이스에 "이런 데이터를 보여 주세요"라고 요청하는 언어이며, 문법이 영어 문장과 비슷해서 비전공자도 비교적 빨리 익힐 수 있습니다.

이 가이드는 프로그래밍을 처음 접하는 분을 위해 썼습니다. 가상의 온라인 쇼핑몰 데이터 하나만 가지고 처음부터 끝까지 설명하므로, 앞에서 본 표를 떠올리며 따라오시면 됩니다. 예제 코드는 직접 입력해 보시는 것을 권합니다. 눈으로 읽을 때보다 손으로 쳐 볼 때 훨씬 오래 기억에 남습니다.

---

## 1. 데이터베이스와 테이블이란 무엇입니까

### 데이터베이스는 '잘 정리된 창고'입니다

데이터베이스(Database)는 데이터를 체계적으로 모아 둔 저장소입니다. 엑셀 파일 하나를 떠올리시면 이해가 쉽습니다. 엑셀 파일 안에 여러 개의 시트가 있듯이, 데이터베이스 안에는 여러 개의 **테이블(Table)**이 있습니다.

### 테이블은 '엑셀 시트'와 닮았습니다

테이블은 행과 열로 이루어진 표입니다.

- **열(Column, 컬럼)**: 데이터의 항목입니다. 예를 들어 "이름", "도시", "가격" 같은 것입니다.
- **행(Row, 레코드)**: 데이터 한 건입니다. 예를 들어 "김민수 고객 한 명"이 한 행입니다.

엑셀과 다른 점은 열마다 **자료형**이 정해져 있다는 것입니다. 가격 열에는 숫자만, 날짜 열에는 날짜만 들어갈 수 있습니다. 덕분에 데이터가 깔끔하게 유지됩니다.

### 이 가이드에서 사용할 쇼핑몰 데이터

우리 쇼핑몰에는 세 개의 테이블이 있습니다.

**customers (고객)**

| customer_id | name | city | joined_at |
|---|---|---|---|
| 1 | 김민수 | 서울 | 2024-01-15 |
| 2 | 이지은 | 부산 | 2024-03-02 |
| 3 | 박서준 | 서울 | 2024-05-20 |
| 4 | 최유나 | 대구 | 2024-07-11 |
| 5 | 정하늘 | 인천 | 2025-01-08 |

**products (상품)**

| product_id | product_name | category | price |
|---|---|---|---|
| 101 | 무선 마우스 | 전자기기 | 25000 |
| 102 | 기계식 키보드 | 전자기기 | 89000 |
| 103 | 텀블러 | 생활용품 | 15000 |
| 104 | 노트 세트 | 문구 | 8000 |
| 105 | 데스크 램프 | 생활용품 | 42000 |

**orders (주문)**

| order_id | customer_id | product_id | quantity | order_date |
|---|---|---|---|---|
| 1001 | 1 | 101 | 2 | 2025-02-01 |
| 1002 | 1 | 103 | 1 | 2025-02-03 |
| 1003 | 2 | 102 | 1 | 2025-02-05 |
| 1004 | 3 | 104 | 5 | 2025-02-10 |
| 1005 | 3 | 101 | 1 | 2025-02-12 |
| 1006 | 2 | 105 | 1 | 2025-02-15 |
| 1007 | 4 | 103 | 3 | 2025-02-20 |

주문 테이블에는 고객 이름이나 상품 이름이 직접 적혀 있지 않고 `customer_id`, `product_id` 같은 번호만 있습니다. 이 번호를 **키(Key)**라고 부릅니다. 각 테이블에서 행을 하나로 특정하는 번호(예: customers의 `customer_id`)를 **기본 키(Primary Key)**, 다른 테이블의 기본 키를 가리키는 번호(예: orders의 `customer_id`)를 **외래 키(Foreign Key)**라고 합니다.

왜 이렇게 나눠 둘까요? 김민수 고객이 이사를 가서 도시가 바뀌었다고 해 봅시다. 주문마다 고객 정보를 복사해 두었다면 주문 수십 건을 모두 고쳐야 합니다. 고객 정보를 한곳에만 두면 한 줄만 고치면 됩니다. 이렇게 나뉜 테이블을 다시 연결하는 방법이 뒤에서 배울 **JOIN**입니다.

참고로 고객 5번 정하늘 님은 아직 한 번도 주문하지 않았습니다. 이 사실은 뒤에서 중요한 예제로 다시 등장합니다.

---

## 2. SELECT: 데이터 조회하기

SQL에서 가장 많이 쓰는 명령은 `SELECT`입니다. "무엇을(SELECT) 어디에서(FROM) 가져올지"를 적습니다.

```sql
SELECT name, city
FROM customers;
```

**설명**: customers 테이블에서 `name`(이름)과 `city`(도시) 열만 가져옵니다. 결과는 다섯 명의 이름과 도시입니다. 문장 끝의 세미콜론(`;`)은 "명령이 여기서 끝납니다"라는 표시입니다.

모든 열을 보고 싶을 때는 별표(`*`)를 씁니다.

```sql
SELECT *
FROM products;
```

**설명**: products 테이블의 모든 열과 모든 행을 가져옵니다. 처음 보는 테이블의 구조를 파악할 때 편리합니다. 다만 실무에서는 데이터가 매우 많을 수 있으므로 필요한 열만 골라 쓰는 습관을 들이시는 것이 좋습니다.

### 계산하고 별명 붙이기

SELECT에서는 간단한 계산도 할 수 있고, `AS`로 결과 열에 알아보기 쉬운 이름을 붙일 수 있습니다.

```sql
SELECT product_name AS 상품명,
       price AS 정가,
       price * 0.9 AS 할인가
FROM products;
```

**설명**: 각 상품의 정가와 10% 할인된 가격을 함께 보여 줍니다. 무선 마우스라면 할인가가 22500으로 나옵니다. 원본 데이터는 바뀌지 않고, 화면에 보여 주는 결과만 계산됩니다.

> **팁**: SQL 키워드(SELECT, FROM 등)는 대소문자를 구분하지 않습니다. 이 가이드에서는 읽기 쉽도록 키워드는 대문자, 테이블과 열 이름은 소문자로 씁니다.

---

## 3. WHERE: 원하는 조건만 골라내기

`WHERE`는 엑셀의 '필터'와 같습니다. 조건에 맞는 행만 남깁니다.

```sql
SELECT name, city
FROM customers
WHERE city = '서울';
```

**설명**: 도시가 '서울'인 고객만 가져옵니다. 결과는 김민수, 박서준 두 명입니다. 문자 값은 반드시 작은따옴표(`'`)로 감싸야 합니다. 숫자는 따옴표 없이 씁니다.

### 자주 쓰는 비교 연산자

| 연산자 | 의미 | 예시 |
|---|---|---|
| `=` | 같다 | `city = '서울'` |
| `<>` 또는 `!=` | 같지 않다 | `city <> '서울'` |
| `>`, `<`, `>=`, `<=` | 크다, 작다 등 | `price >= 30000` |
| `BETWEEN A AND B` | A 이상 B 이하 | `price BETWEEN 10000 AND 30000` |
| `IN (...)` | 목록 중 하나 | `city IN ('부산', '대구')` |
| `LIKE` | 패턴 일치 | `name LIKE '김%'` |
| `IS NULL` | 값이 비어 있다 | `city IS NULL` |

```sql
SELECT product_name, price
FROM products
WHERE price >= 30000;
```

**설명**: 가격이 3만 원 이상인 상품을 찾습니다. 기계식 키보드(89000)와 데스크 램프(42000)가 나옵니다.

### 조건 여러 개 조합하기

`AND`는 "둘 다 만족", `OR`는 "둘 중 하나라도 만족"입니다.

```sql
SELECT product_name, category, price
FROM products
WHERE category = '생활용품'
  AND price < 20000;
```

**설명**: 생활용품이면서 2만 원 미만인 상품, 즉 텀블러만 나옵니다.

```sql
SELECT name
FROM customers
WHERE name LIKE '%수%';
```

**설명**: `%`는 "아무 글자나 몇 글자든"이라는 뜻입니다. `'%수%'`는 이름 어딘가에 '수'가 들어간 사람을 찾으므로 김민수가 나옵니다. `'김%'`이라고 쓰면 '김'으로 시작하는 이름을 찾습니다.

---

## 4. ORDER BY와 LIMIT: 정렬하고 개수 제한하기

결과를 원하는 순서로 보려면 `ORDER BY`를 씁니다. `ASC`는 오름차순(작은 값부터, 기본값), `DESC`는 내림차순(큰 값부터)입니다.

```sql
SELECT product_name, price
FROM products
ORDER BY price DESC;
```

**설명**: 비싼 상품부터 보여 줍니다. 기계식 키보드 → 데스크 램프 → 무선 마우스 → 텀블러 → 노트 세트 순서입니다.

상위 몇 개만 보고 싶다면 `LIMIT`을 덧붙입니다.

```sql
SELECT product_name, price
FROM products
ORDER BY price DESC
LIMIT 3;
```

**설명**: 가장 비싼 상품 3개만 가져옵니다. "매출 상위 10개 상품" 같은 보고서를 만들 때 자주 쓰는 패턴입니다. 참고로 SQL Server에서는 `LIMIT` 대신 `SELECT TOP 3 ...`처럼 씁니다. 이렇게 데이터베이스 제품마다 문법이 조금씩 다른 부분이 있으니, 회사에서 쓰는 제품의 문법을 확인해 보시기 바랍니다.

정렬 기준을 여러 개 둘 수도 있습니다.

```sql
SELECT name, city, joined_at
FROM customers
ORDER BY city ASC, joined_at DESC;
```

**설명**: 먼저 도시 이름순으로 정렬하고, 도시가 같으면 최근 가입한 고객이 위로 오게 합니다. 서울에서는 박서준(2024-05-20)이 김민수(2024-01-15)보다 먼저 나옵니다.

---

## 5. 집계 함수와 GROUP BY: 숫자로 요약하기

실무에서 가장 많이 받는 질문은 "몇 건이에요?", "합계가 얼마예요?", "평균은요?"일 것입니다. 이럴 때 **집계 함수**를 씁니다.

| 함수 | 의미 |
|---|---|
| `COUNT()` | 개수 |
| `SUM()` | 합계 |
| `AVG()` | 평균 |
| `MAX()` / `MIN()` | 최댓값 / 최솟값 |

```sql
SELECT COUNT(*) AS 주문건수,
       SUM(quantity) AS 총판매수량
FROM orders;
```

**설명**: 전체 주문은 7건이고, 판매된 수량의 합은 2+1+1+5+1+1+3 = 14개입니다. 집계 함수는 여러 행을 한 줄로 요약합니다.

### GROUP BY: 그룹별로 나눠서 집계하기

"전체 합계"가 아니라 "카테고리별 합계"가 궁금할 때는 `GROUP BY`를 씁니다. 엑셀의 피벗 테이블과 같은 역할입니다.

```sql
SELECT category,
       COUNT(*) AS 상품수,
       AVG(price) AS 평균가격
FROM products
GROUP BY category;
```

**설명**: 상품을 카테고리별로 묶은 뒤 각 그룹의 상품 수와 평균 가격을 계산합니다.

| category | 상품수 | 평균가격 |
|---|---|---|
| 문구 | 1 | 8000 |
| 생활용품 | 2 | 28500 |
| 전자기기 | 2 | 57000 |

(결과 행의 순서는 데이터베이스마다 다를 수 있습니다. 순서가 중요하다면 `ORDER BY`를 함께 쓰십시오.)

```sql
SELECT customer_id,
       COUNT(*) AS 주문건수
FROM orders
GROUP BY customer_id;
```

**설명**: 고객 번호별로 주문 건수를 셉니다. 1번, 2번, 3번 고객은 2건, 4번 고객은 1건입니다. 5번 고객은 주문이 없으므로 결과에 나오지 않습니다.

### HAVING: 그룹에 조건 걸기

WHERE는 **묶기 전의 행**을 거르고, HAVING은 **묶은 후의 그룹**을 거릅니다.

```sql
SELECT customer_id,
       COUNT(*) AS 주문건수
FROM orders
GROUP BY customer_id
HAVING COUNT(*) >= 2;
```

**설명**: 주문을 2건 이상 한 고객만 남깁니다. 결과는 1번, 2번, 3번 고객입니다. "주문 건수"는 묶은 다음에야 알 수 있는 값이므로 WHERE가 아니라 HAVING에 써야 합니다.

### SQL을 쓰는 순서와 실행되는 순서

지금까지 나온 절은 반드시 다음 순서로 써야 합니다.

```
SELECT → FROM → WHERE → GROUP BY → HAVING → ORDER BY → LIMIT
```

그런데 데이터베이스가 실제로 처리하는 순서는 대략 이렇습니다.

```
FROM → WHERE → GROUP BY → HAVING → SELECT → ORDER BY → LIMIT
```

즉 "테이블을 가져와서(FROM) → 행을 거르고(WHERE) → 묶고(GROUP BY) → 그룹을 거르고(HAVING) → 보여 줄 열을 고르고(SELECT) → 정렬한다(ORDER BY)"는 흐름입니다. 이 순서를 알면 "왜 WHERE에서는 SELECT에서 붙인 별명을 쓸 수 없는지" 같은 궁금증이 자연스럽게 풀립니다.

---

## 6. JOIN: 여러 테이블 연결하기

주문 테이블만 보면 "고객 1번이 상품 101번을 샀다"는 것만 알 수 있습니다. 사람이 읽기 좋게 "김민수 님이 무선 마우스를 샀다"로 보려면 테이블을 연결해야 합니다. 이것이 **JOIN**입니다.

### INNER JOIN: 양쪽에 모두 있는 것만

```sql
SELECT o.order_id,
       c.name,
       o.order_date
FROM orders AS o
INNER JOIN customers AS c
        ON o.customer_id = c.customer_id;
```

**설명**:
- `orders AS o`, `customers AS c`는 테이블에 짧은 별명을 붙인 것입니다. 이후 `o.order_id`처럼 "어느 테이블의 열인지" 표시할 때 씁니다.
- `ON o.customer_id = c.customer_id`는 "주문의 고객 번호와 고객 테이블의 고객 번호가 같은 행끼리 이어 붙이라"는 연결 조건입니다.
- 결과는 주문 7건 각각에 고객 이름이 붙은 표입니다.

### 세 테이블을 한 번에 연결하기

```sql
SELECT o.order_id,
       c.name AS 고객명,
       p.product_name AS 상품명,
       o.quantity AS 수량,
       p.price * o.quantity AS 주문금액
FROM orders AS o
JOIN customers AS c ON o.customer_id = c.customer_id
JOIN products  AS p ON o.product_id  = p.product_id
ORDER BY o.order_id;
```

**설명**: 주문에 고객 정보와 상품 정보를 모두 붙이고, 가격 × 수량으로 주문 금액을 계산합니다. 그냥 `JOIN`이라고 쓰면 `INNER JOIN`과 같습니다. 결과의 첫 줄은 "1001, 김민수, 무선 마우스, 2, 50000"입니다.

### JOIN과 GROUP BY를 함께 쓰기

이제 실무에서 정말 자주 쓰는 "고객별 총 구매 금액"을 구해 보겠습니다.

```sql
SELECT c.name AS 고객명,
       SUM(p.price * o.quantity) AS 총구매금액
FROM orders AS o
JOIN customers AS c ON o.customer_id = c.customer_id
JOIN products  AS p ON o.product_id  = p.product_id
GROUP BY c.name
ORDER BY 총구매금액 DESC;
```

**설명**: 세 테이블을 연결한 뒤 고객 이름별로 묶어 금액을 합산하고, 많이 산 순서로 정렬합니다.

| 고객명 | 총구매금액 |
|---|---|
| 이지은 | 131000 |
| 김민수 | 65000 |
| 박서준 | 65000 |
| 최유나 | 45000 |

(김민수 님과 박서준 님은 금액이 같으므로 두 사람의 순서는 바뀌어 나올 수 있습니다.)

> **참고**: 실무에서는 동명이인이 있을 수 있으므로 `GROUP BY c.customer_id, c.name`처럼 고유한 번호를 함께 묶는 것이 더 안전합니다.

### LEFT JOIN: 한쪽은 모두 남기기

위 결과에는 정하늘 님이 없습니다. INNER JOIN은 양쪽에 짝이 있는 행만 남기기 때문입니다. "주문이 없는 고객까지 모두 보여 달라"고 할 때는 `LEFT JOIN`을 씁니다.

```sql
SELECT c.name,
       o.order_id
FROM customers AS c
LEFT JOIN orders AS o
       ON c.customer_id = o.customer_id
ORDER BY c.customer_id;
```

**설명**: 왼쪽 테이블(customers)의 모든 행을 남기고, 오른쪽(orders)에 짝이 있으면 붙이고, 없으면 빈 값(`NULL`)으로 채웁니다. 정하늘 님 행에는 `order_id`가 `NULL`로 나옵니다.

이를 활용하면 "한 번도 주문하지 않은 고객"을 찾을 수 있습니다.

```sql
SELECT c.name
FROM customers AS c
LEFT JOIN orders AS o
       ON c.customer_id = o.customer_id
WHERE o.order_id IS NULL;
```

**설명**: 짝이 없어서 주문 번호가 비어 있는 고객만 남기므로 결과는 정하늘 님입니다. 휴면 고객에게 쿠폰을 보내는 마케팅 업무에 바로 쓸 수 있는 쿼리입니다.

---

## 7. 서브쿼리: 쿼리 안의 쿼리

서브쿼리는 괄호 안에 넣은 또 하나의 SELECT 문입니다. "먼저 이것을 구하고, 그 결과로 다시 조회한다"는 두 단계를 한 번에 처리합니다.

### 평균보다 비싼 상품 찾기

```sql
SELECT product_name, price
FROM products
WHERE price > (SELECT AVG(price) FROM products);
```

**설명**: 괄호 안의 쿼리가 먼저 실행되어 전체 상품 평균 가격(179000 ÷ 5 = 35800원)을 구합니다. 바깥 쿼리는 그보다 비싼 상품, 즉 기계식 키보드와 데스크 램프를 돌려줍니다. 평균값을 직접 계산해서 적어 넣을 필요가 없으므로 상품 가격이 바뀌어도 쿼리를 고칠 필요가 없습니다.

### IN과 함께 쓰기

```sql
SELECT name
FROM customers
WHERE customer_id IN (
    SELECT customer_id
    FROM orders
    WHERE product_id = 101
);
```

**설명**: 안쪽 쿼리가 무선 마우스(101번)를 주문한 고객 번호 목록(1, 3)을 만들고, 바깥 쿼리가 그 번호에 해당하는 이름(김민수, 박서준)을 찾습니다.

반대로 `NOT IN`을 쓰면 앞에서 LEFT JOIN으로 구했던 "주문하지 않은 고객"도 찾을 수 있습니다.

```sql
SELECT name
FROM customers
WHERE customer_id NOT IN (SELECT customer_id FROM orders);
```

**설명**: 주문 테이블에 한 번도 등장하지 않은 고객, 즉 정하늘 님이 나옵니다. 같은 답을 여러 방법으로 구할 수 있다는 점이 SQL의 재미있는 부분입니다. 다만 안쪽 쿼리 결과에 `NULL`이 섞여 있으면 `NOT IN`은 아무 결과도 돌려주지 않는 함정이 있으니, 그럴 가능성이 있다면 LEFT JOIN 방식이 더 안전합니다.

---

## 8. 데이터 추가, 수정, 삭제하기

지금까지는 데이터를 **읽기만** 했습니다. 이제 데이터를 **바꾸는** 명령을 배웁니다. 이 명령들은 실제 데이터를 변경하므로 특히 조심해서 쓰셔야 합니다. 회사 데이터베이스에서는 조회 권한만 받는 경우가 많으니, 아래 내용은 연습용 환경에서 익히시기 바랍니다.

### INSERT: 새 데이터 추가

```sql
INSERT INTO customers (customer_id, name, city, joined_at)
VALUES (6, '한소희', '광주', '2025-03-01');
```

**설명**: customers 테이블에 새 고객 한 명을 추가합니다. 괄호 안의 열 순서와 VALUES의 값 순서가 일대일로 대응해야 합니다. 이미 존재하는 `customer_id`(예: 1)를 넣으려 하면 기본 키 중복 오류가 납니다.

### UPDATE: 기존 데이터 수정

```sql
UPDATE products
SET price = 27000
WHERE product_id = 101;
```

**설명**: 무선 마우스(101번)의 가격을 27000원으로 바꿉니다. `SET`에 바꿀 내용을, `WHERE`에 바꿀 대상을 씁니다.

### DELETE: 데이터 삭제

```sql
DELETE FROM customers
WHERE customer_id = 6;
```

**설명**: 방금 추가한 6번 고객을 삭제합니다.

> **⚠️ 반드시 기억하실 점**: UPDATE와 DELETE에서 `WHERE`를 빠뜨리면 **테이블의 모든 행**이 바뀌거나 지워집니다. `UPDATE products SET price = 27000;`을 실행하면 모든 상품 가격이 27000원이 됩니다. 실행 전에 같은 WHERE 조건으로 SELECT를 먼저 해 보는 습관을 들이십시오.

```sql
-- 1단계: 바꿀 대상을 먼저 눈으로 확인합니다
SELECT * FROM products WHERE product_id = 101;

-- 2단계: 확인한 조건 그대로 UPDATE를 실행합니다
UPDATE products SET price = 27000 WHERE product_id = 101;
```

**설명**: `--`로 시작하는 줄은 **주석**이며 실행되지 않습니다. 메모를 남길 때 씁니다. 많은 데이터베이스는 **트랜잭션**(`BEGIN` → 작업 → `COMMIT` 또는 `ROLLBACK`) 기능을 제공하므로, 실수했을 때 `ROLLBACK`으로 되돌릴 수 있는지도 미리 알아 두시면 좋습니다.

---

## 9. 초보자가 자주 하는 실수

**1) 문자열에 따옴표를 빠뜨리거나 큰따옴표를 씀**
`WHERE city = 서울`은 오류가 납니다. `WHERE city = '서울'`처럼 작은따옴표를 쓰십시오. 큰따옴표는 데이터베이스에 따라 열 이름으로 해석될 수 있습니다.

**2) NULL을 `=`로 비교함**
`WHERE city = NULL`은 아무 결과도 돌려주지 않습니다. NULL은 "값이 없음"이라서 같다/다르다로 비교할 수 없기 때문입니다. 반드시 `IS NULL` 또는 `IS NOT NULL`을 쓰십시오.

**3) GROUP BY에 없는 열을 SELECT에 넣음**
```sql
-- 잘못된 예
SELECT category, product_name, COUNT(*)
FROM products
GROUP BY category;
```
**설명**: 카테고리 하나에 상품이 여러 개인데 `product_name`을 무엇으로 보여 줄지 정할 수 없습니다. 대부분의 데이터베이스는 오류를 내고, 일부는 임의의 값 하나를 보여 줘서 더 헷갈리게 만듭니다. GROUP BY를 쓸 때 SELECT에는 **묶은 열**과 **집계 함수**만 넣는다고 기억하십시오.

**4) 집계 결과를 WHERE로 거르려 함**
`WHERE COUNT(*) >= 2`는 오류입니다. 그룹에 대한 조건은 `HAVING`에 씁니다.

**5) AND와 OR를 섞을 때 괄호를 빠뜨림**
```sql
SELECT * FROM products
WHERE category = '전자기기' OR category = '생활용품' AND price < 20000;
```
**설명**: AND가 OR보다 먼저 계산되므로 이 쿼리는 "전자기기 전부" 또는 "2만 원 미만 생활용품"을 찾습니다. 의도가 "전자기기나 생활용품 중 2만 원 미만"이었다면 `WHERE (category = '전자기기' OR category = '생활용품') AND price < 20000`처럼 괄호로 묶어야 합니다.

**6) JOIN 조건을 빠뜨림**
ON 조건 없이 테이블을 연결하면 모든 행끼리 짝을 지어 결과가 폭발적으로 늘어납니다. 고객 5명 × 주문 7건이면 35행이 됩니다. 결과 행 수가 예상보다 훨씬 많다면 JOIN 조건부터 확인하십시오.

**7) UPDATE, DELETE에서 WHERE를 빠뜨림**
앞에서 강조한 내용이지만 가장 치명적인 실수이므로 한 번 더 적습니다.

---

## 10. 어떻게 연습하면 좋을까요

**1) 설치 없이 바로 시작하기**
웹 브라우저에서 SQL을 실행해 볼 수 있는 무료 사이트(예: DB Fiddle, SQLite Online 등)가 있습니다. 회원가입 없이 이 가이드의 쇼핑몰 테이블을 만들어 바로 연습할 수 있습니다. 아래 코드를 붙여 넣으면 고객 테이블이 만들어집니다.

```sql
CREATE TABLE customers (
    customer_id INTEGER PRIMARY KEY,
    name        TEXT,
    city        TEXT,
    joined_at   DATE
);

INSERT INTO customers VALUES
(1, '김민수', '서울', '2024-01-15'),
(2, '이지은', '부산', '2024-03-02'),
(3, '박서준', '서울', '2024-05-20'),
(4, '최유나', '대구', '2024-07-11'),
(5, '정하늘', '인천', '2025-01-08');
```

**설명**: `CREATE TABLE`은 테이블의 열 이름과 자료형을 정의해 새 테이블을 만드는 명령입니다. `INTEGER`는 정수, `TEXT`는 문자, `DATE`는 날짜를 뜻합니다. 열 목록을 생략한 INSERT는 테이블에 정의된 열 순서대로 값을 넣습니다. 같은 방식으로 products와 orders 테이블도 만들어 보십시오.

**2) 내 업무 질문을 SQL로 바꿔 보기**
"지난달 가장 많이 팔린 상품은?", "지역별 고객 수는?"처럼 평소 궁금했던 질문을 먼저 한국어로 적고, 그것을 SQL로 옮겨 보십시오. 아래는 이 가이드의 데이터로 풀어 볼 수 있는 연습 문제입니다.

1. 2025년 2월 10일 이후의 주문만 조회하기
2. 도시별 고객 수를 구하고 많은 순으로 정렬하기
3. 카테고리별 총 판매 수량 구하기 (orders와 products를 JOIN)
4. 가장 비싼 상품을 산 고객의 이름 찾기 (서브쿼리 활용)
5. 텀블러를 산 고객의 이름과 도시 조회하기

**3) 결과를 손으로 검산하기**
데이터가 작을 때는 쿼리 결과를 직접 계산해 보고 맞는지 확인하십시오. 이 습관이 있으면 실무에서 큰 데이터를 다룰 때도 "이 숫자가 이상한데?"라는 감각이 생깁니다.

**4) 조금씩 쌓아 올리기**
복잡한 쿼리를 한 번에 쓰려고 하지 마십시오. FROM과 SELECT로 데이터를 먼저 보고, WHERE를 붙이고, JOIN을 붙이고, 마지막에 GROUP BY를 붙이는 식으로 한 단계씩 실행하며 결과를 확인하면 어디서 잘못되었는지 금방 찾을 수 있습니다.

---

## 마치며

이 가이드에서는 데이터베이스와 테이블의 개념부터 시작해 SELECT, WHERE, ORDER BY, 집계와 GROUP BY, JOIN, 서브쿼리, 그리고 INSERT·UPDATE·DELETE까지 살펴보았습니다. 사실 실무에서 쓰는 SQL의 대부분은 이 범위 안에 있습니다. 처음에는 오류 메시지가 낯설고 결과가 예상과 달라 당황스러우시겠지만, 그것도 모두 배우는 과정입니다.

오늘 배운 쿼리 하나를 내일 업무에 적용해 보시기 바랍니다. 개발팀에 요청하고 기다리던 데이터를 직접 뽑아 보는 순간, SQL이 얼마나 든든한 도구인지 실감하실 것입니다. 여러분의 첫걸음을 응원합니다.
