---
title: "[Ontology] SPARQL의 트리플 패턴"
date: 2027-01-01 20:29:07 +0900
categories: [onto-basics, study]
tags: [ontology, knowledge-graph, sparql, rdf]
excerpt: "조건에 맞는 논문을 이미 찾았는데 제목을 꺼내는 줄이 따로 필요한 이유"
summary:
  - "다대다 관계를 테이블로 정규화하면 연결 테이블이 생기고, 질문 하나에도 JOIN이 여러 번 필요하다."
  - "SPARQL은 WHERE에 적은 트리플 패턴을 그래프와 맞춰 보고, 맞는 값을 변수에 바인딩한다."
  - "SELECT는 변수에 담긴 값을 표로 돌려주고, CONSTRUCT는 그 값으로 새 그래프를 만든다."
  - "FILTER는 바인딩된 값에 조건을 걸고, OPTIONAL은 없을 수도 있는 패턴을 표시한다."
---

## 논문을 찾고도 한 줄 더 써야 하는 제목

SPARQL은 트리플(Triple)로 이루어진 그래프에 질의하는 언어다. 강형원이 쓴 논문 가운데 키워드가 Anomaly Detection인 논문의 제목을 찾으려면 이렇게 쓴다.

```sparql
PREFIX ex: <http://example.org/research#>
SELECT ?title
WHERE {
    ?paper ex:writtenBy  ex:강형원 .
    ?paper ex:hasKeyword ex:AnomalyDetection .
    ?paper ex:hasTitle   ?title .
}
```

처음 이 쿼리를 봤을 때 나는 `WHERE`의 마지막 줄이 굳이 필요한가 싶었다. 저자와 키워드로 논문을 골랐으니 제목을 뽑는 일은 두 번째 줄에서 이미 끝난 것 같았기 때문이다.

그런데 마지막 줄을 지우면 논문은 그대로 찾으면서도 제목은 나오지 않는다. 반대로 DOI를 함께 보려고 비슷한 줄을 하나 더하면, 이번에는 멀쩡히 있던 논문이 목록에서 사라지기도 한다. 한 줄이 하는 일을 SQL의 `WHERE` 조건처럼 읽으면 두 결과가 모두 이상해 보인다.

## 다대다 관계에서 늘어나는 SQL JOIN

논문 한 편에는 저자가 여럿이고 키워드도 여럿이다. 저자 한 명도 논문을 여러 편 쓰니 둘은 다대다 관계인데, 이걸 테이블 하나에 담으면 저자와 키워드의 조합마다 행이 필요하다.

![논문 P001 하나가 저자 2명과 키워드 2개의 조합 때문에 네 행으로 저장되어 제목과 연도가 반복된 테이블](/assets/images/posts/ontology/s10-many-to-many-rows.jpg)

저자 2명, 키워드 2개인 논문 한 편이 네 행이 되고, 제목과 연도는 네 번 반복된다. 출처: [DSBA 세미나 10강](https://www.youtube.com/watch?v=f0WV7b3lGqM&t=122s)
{: .image-source}

중복을 줄이려면 논문, 저자, 키워드를 각각 테이블로 나누고 그 사이를 잇는 연결 테이블을 둔다. 대신 도입부와 같은 질문을 하려면 나눠 둔 테이블 다섯 개를 다시 붙여야 한다.

```sql
SELECT p.Title
FROM Paper p
JOIN PaperAuthor pa  ON p.PaperID = pa.PaperID
JOIN Author a        ON pa.AuthorID = a.AuthorID
JOIN PaperKeyword pk ON p.PaperID = pk.PaperID
JOIN Keyword k       ON pk.KeywordID = k.KeywordID
WHERE a.Name = '강형원'
  AND k.Keyword = 'Anomaly Detection';
```

질문에 있던 조건은 `WHERE`의 두 줄뿐이고, `JOIN` 네 번은 "이 논문을 이 사람이 썼다" 같은 관계를 키로 되살리는 작업이다. 반면 지식그래프는 그 관계를 (Paper003, writtenBy, 강형원)이라는 트리플로 저장한다. 저자가 한 명 늘면 트리플을 하나 더할 뿐, 제목이나 연도를 다시 적지 않는다.

제목을 꺼내는 방식도 다르다. SQL에서는 논문을 찾으면 행 전체를 얻고 제목은 그 행의 한 칸이라, `SELECT p.Title`만 적으면 된다. 이 감각으로 SPARQL을 읽으면 논문을 찾은 순간 제목도 따라온 것처럼 보인다.

## 변수에 값을 바인딩하는 트리플 패턴

SPARQL의 `WHERE`에는 트리플과 똑같이 주어, 서술어, 목적어를 한 줄에 적는다. 이 중 모르는 자리를 `?paper`처럼 물음표로 시작하는 변수로 비워 두면 트리플 패턴이 된다. 쿼리 엔진은 그래프에서 이 모양에 맞는 트리플을 찾아 빈자리의 값을 변수에 넣는데, 이를 바인딩이라고 한다. `ex:`는 `PREFIX`에서 정한 긴 주소를 줄여 쓴 표기이고, 뒤에 오는 이름에 공백을 쓸 수 없어 Anomaly Detection은 붙여 썼다.

첫 줄의 서술어는 `writtenBy`, 목적어는 강형원이므로 비어 있는 주어만 찾으면 된다.

![논문 세 편의 트리플 목록에서 Paper002와 Paper003의 writtenBy 강형원이 빨간 상자로 표시되어 있다](/assets/images/posts/ontology/s10-first-pattern.jpg)

빨간 상자가 첫 줄에 맞는 트리플이다. 두 트리플의 주어인 Paper002와 Paper003이 `?paper`의 후보가 된다. 출처: [DSBA 세미나 10강](https://www.youtube.com/watch?v=f0WV7b3lGqM&t=370s)
{: .image-source}

둘째 줄에도 `?paper`가 나온다. 같은 변수는 어느 줄에서나 같은 대상을 가리켜야 하므로, 두 후보 가운데 키워드까지 맞는 논문만 남는다.

![Paper001은 흐리게 처리되고 Paper003의 hasKeyword Anomaly Detection만 빨간 상자로 표시되어 있다](/assets/images/posts/ontology/s10-second-pattern.jpg)

첫 줄에서 빠진 Paper001은 흐려졌고, 남은 두 편 중 Paper003만 둘째 줄에 맞는다. 출처: [DSBA 세미나 10강](https://www.youtube.com/watch?v=f0WV7b3lGqM&t=436s)
{: .image-source}

이 시점에 `?paper`에 담긴 값은 `ex:Paper003`이라는 식별자 하나다. 그림에서는 제목과 연도가 Paper003 아래에 모여 있어서 한 덩어리처럼 보이지만, 그래프에는 (Paper003, hasTitle, "Transformer-based ...")라는 트리플이 저자나 키워드와 따로 들어 있다. 앞의 두 줄은 이 트리플을 건드리지 않았으니 `?title`에 들어갈 값도 아직 없다. 셋째 줄 `?paper ex:hasTitle ?title`이 Paper003에서 제목으로 이어진 관계를 따라가야 비로소 값이 채워진다.

**트리플 패턴은 조건을 거는 줄이면서 값을 꺼내는 줄이기도 하다.** 첫째와 둘째 줄은 `?paper`를 좁히고, 셋째 줄은 `?title`을 채운다. 논문을 고르는 일과 제목을 꺼내는 일을 같은 문법으로 쓰는 셈이다.

다만 위에서 아래로 좁혀 가는 설명은 이해하기 쉽게 순서를 붙인 것이다. [SPARQL 1.1 명세](https://www.w3.org/TR/sparql11-query/#BasicGraphPatterns)는 이렇게 이어 쓴 패턴을 트리플 패턴의 집합으로 정의한다. 그래서 제목 줄을 맨 위로 옮겨도 결과는 같다. 세 줄을 잇는 것은 공통으로 쓴 `?paper`이고, SQL의 `ON p.PaperID = pa.PaperID`가 하던 일을 이 변수가 맡는다.

## SELECT와 CONSTRUCT의 출력 형태

`WHERE`가 변수에 값을 채우고 나면 그 값을 어떤 모양으로 돌려줄지 정해야 한다. `SELECT`는 적어 둔 변수만 열로 뽑아 표로 돌려준다. 도입부의 쿼리에서 `?paper`를 찾고도 결과에 제목만 나오는 이유는 `SELECT`에 `?title`만 적었기 때문이다.

`CONSTRUCT`는 표 대신 새 그래프를 만든다. 중괄호 안에 만들 트리플의 모양을 적어 두면 `WHERE`에서 찾은 값이 변수 자리에 들어간다. 예를 들어 저자와 키워드는 논문을 거쳐야만 이어지는데, 둘을 바로 잇는 그래프를 만들 수 있다.

```sparql
PREFIX ex: <http://example.org/research#>
CONSTRUCT {
    ex:강형원 ex:worksOn ?keyword .
}
WHERE {
    ?paper ex:writtenBy  ex:강형원 .
    ?paper ex:hasKeyword ?keyword .
}
```

`worksOn`은 원래 데이터에 없던 관계다. 앞의 그림에서 강형원이 쓴 논문은 두 편이고 키워드는 각각 두 개라 `WHERE`가 찾는 조합은 네 가지인데, 만들어지는 트리플은 세 개다.

```turtle
ex:강형원 ex:worksOn ex:TimeSeries .
ex:강형원 ex:worksOn ex:Forecasting .
ex:강형원 ex:worksOn ex:AnomalyDetection .
```

Time Series는 두 논문에 모두 있지만, 그래프는 트리플의 집합이라 같은 트리플이 두 번 들어가지 않는다. 사람이 읽을 목록이 필요하면 `SELECT`를, 결과를 다시 그래프로 저장하거나 이어서 질의하려면 `CONSTRUCT`를 쓰면 된다.

## FILTER와 OPTIONAL의 결과 제외 조건

트리플 패턴은 모양이 맞는지만 보기 때문에 "2025년 이후"처럼 값을 비교하는 조건은 `FILTER`로 쓴다. 이때도 연도를 먼저 변수에 담아야 한다.

```sparql
PREFIX ex: <http://example.org/research#>
SELECT ?title
WHERE {
    ?paper ex:writtenBy       ex:강형원 .
    ?paper ex:publicationYear ?year .
    ?paper ex:hasTitle        ?title .
    FILTER(?year >= 2025)
}
```

강형원의 논문 두 편 중 2025년에 나온 Paper002의 제목만 남는다. 여기서 `publicationYear` 줄을 빠뜨리면 `?year`에 값이 없어 비교할 수 없고, 명세에 따르면 `FILTER`는 계산 중 오류가 난 결과도 제외한다. 쿼리가 멈추지 않고 빈 결과만 돌아오니 조건에 맞는 논문이 없다고 착각하기 쉽다.

DOI를 더했을 때 논문이 사라지는 이유도 패턴의 성격에 있다. 세 논문 중 Paper003에만 DOI가 없다고 하자. `?paper ex:hasDOI ?doi`를 그냥 추가하면 DOI를 꺼내는 줄이 DOI가 있어야 한다는 조건으로도 작동해서 Paper003이 통째로 빠진다. 값이 없어도 되는 줄은 `OPTIONAL`로 감싼다.

```sparql
PREFIX ex: <http://example.org/research#>
SELECT ?title ?doi
WHERE {
    ?paper ex:hasTitle ?title .
    OPTIONAL { ?paper ex:hasDOI ?doi . }
}
```

이렇게 쓰면 세 논문의 제목이 모두 나오고 Paper003은 DOI 칸만 비어 있다. SQL로 치면 `LEFT JOIN`과 비슷하다.

## 마무리

제목 줄은 이미 찾은 논문을 한 번 더 확인하는 줄이 아니었다. 그래프에서 논문을 찾았다는 말은 식별자를 얻었다는 뜻이고, 제목은 거기서 관계를 하나 더 따라가야 나온다. DOI 줄 때문에 논문이 빠지는 것도 같은 규칙에서 나온 결과다.

그래서 SPARQL 쿼리를 쓸 때는 출력할 변수마다 그 값을 채우는 패턴이 `WHERE`에 있는지부터 보고, 그 관계가 빠진 대상도 결과에 남겨야 하는지 정하면 된다. 남겨야 한다면 그 줄이 `OPTIONAL`의 자리다.

# Reference

- [[DSBA Study] Ontology & Knowledge Graph 3주차 S10. RDF 데이터 파이프라인 실습](https://www.youtube.com/watch?v=f0WV7b3lGqM)
- [SPARQL 1.1 Query Language (W3C)](https://www.w3.org/TR/sparql11-query/)
