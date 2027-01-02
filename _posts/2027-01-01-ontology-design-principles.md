---
title: "[Ontology] 온톨로지 설계 원칙과 FAIR"
date: 2027-01-01 20:27:07 +0900
categories: [onto-basics, study]
tags: [ontology, design-principles, fair, uri]
excerpt: "적게 정의하라는 원칙과 확실하게 정의하라는 원칙을 함께 지키는 방법, 그리고 공개한 뒤에도 깨지지 않는 주소"
summary:
  - "Gruber는 온톨로지를 목적에 맞게 만드는 설계물로 보고 명확성, 정합성, 확장성, 최소 인코딩 편향, 최소 존재론적 개입을 기준으로 제안했다."
  - "명확성과 최소 존재론적 개입은 적용되는 대상이 달라서 함께 지킬 수 있다."
  - "물리량 온톨로지는 한 원칙을 고치다가 다른 원칙이 깨져 설계를 두 번 고쳤다."
  - "FAIR 지침은 완성된 온톨로지를 다른 사람이 찾고 재사용하도록 URI, 문서, 웹 접근 방식을 정한다."
---

## 서로 다른 길이가 된 6피트와 2야드

6피트와 2야드는 같은 길이다. 그런데 물리량을 '크기와 단위의 쌍'으로 정의한 온톨로지(Ontology)에서는 둘이 다른 길이라는 결론이 나온다. 크기와 단위가 무엇인지는 분명히 적혀 있었고, 추론 과정에도 틀린 곳이 없었다.

이 사례가 실린 Gruber의 1995년 논문은 온톨로지의 설계 원칙을 제안하는데, 그중 두 가지는 반대로 들린다. 하나는 용어를 확실하게 정의하라고 하고, 다른 하나는 되도록 적게 정의하라고 한다.

6피트와 2야드를 다시 같게 만들려면 길이를 더 자세히 정의해야 할까, 덜 정의해야 할까? 게다가 이 문제를 풀고 나서도 웹에 공개하는 주소에 버전 번호 하나를 넣으면 같은 개념이 또 둘로 갈라진다.

## Gruber의 온톨로지 설계 5원칙

기존의 존재론은 학생을 사람의 한 종류로 볼지, 사람이 일정 기간 맡는 역할로 볼지를 두고 어느 쪽이 현실을 더 잘 반영하는지 따졌다. 반면 Gruber는 온톨로지를 지식을 공유하려고 사람이 만드는 설계물로 본다. 그래서 평가할 때도 참인지보다 목적에 맞게 만들었는지를 묻는다.

여기서 목적은 서로 다른 시스템이 같은 용어를 같은 뜻으로 쓰는 것이다. 어떤 시스템이 온톨로지의 정의에 어긋나지 않게 용어를 쓰겠다고 약속하는 일을 ontological commitment라고 한다. 두 시스템이 '저자'의 뜻에 합의했더라도 각자 아는 저자 목록까지 같을 필요는 없다. 이 합의가 잘 만들어졌는지를 판단하는 기준이 다섯 가지 원칙이다.

- 명확성(Clarity): 용어의 뜻이 누구에게나 똑같이 전달되어야 한다.
- 정합성(Coherence): 온톨로지에서 추론한 결론이 정의와 모순되면 안 된다.
- 확장성(Extendibility): 기존 정의를 고치지 않고 새 용어를 덧붙일 수 있어야 한다.
- 최소 인코딩 편향(Minimal encoding bias): 표기나 구현의 편의 때문에 정의가 달라지면 안 된다.
- 최소 존재론적 개입(Minimal ontological commitment): 따르기로 약속할 내용을 지식 공유에 필요한 만큼만 정하고, 나머지는 쓰는 쪽에 맡긴다.

## 명확성과 최소 존재론적 개입의 적용 대상

다섯 원칙을 나란히 놓으면 첫 번째와 마지막이 부딪치는 것처럼 보인다. 뜻을 명확하게 하려면 해석의 여지를 좁혀야 하는데, 개입을 줄이려면 여지를 많이 남겨야 하기 때문이다.

![명확성은 정의하기로 한 용어를 얼마나 또렷하게 적을지, 최소 개입은 용어를 몇 개나 정의할지를 다룬다고 비교한 슬라이드](/assets/images/posts/ontology/s02-clarity-commitment.jpg)

위쪽 두 줄만 보면 모순이지만, 아래쪽에서 두 원칙이 다루는 대상이 갈린다. 출처: [DSBA 세미나 2강](https://www.youtube.com/watch?v=Jo-LC_QRomQ&t=610s)
{: .image-source}

최소 개입은 무엇을 온톨로지에 넣을지 정할 때 적용된다. 명확성은 그다음, 넣기로 한 용어를 적을 때 적용된다. Gruber의 설명도 어떤 구분을 둘 가치가 있다고 정했다면 그 정의는 가능한 한 빈틈없이 하라는 것이다. **적게 정의하되, 정의하기로 한 것은 확실하게 정의하면 두 원칙을 함께 지킬 수 있다.**

예를 들어 저자와 기관을 잇는 관계(Relation)를 `hasAffiliation`이라고만 적으면 저자의 현재 소속인지 논문을 낼 당시의 소속인지 알 수 없다. 당시 소속만 필요하다면 관계는 그것 하나만 두되, 이름을 `hasPublicationAffiliation`으로 짓고 정의와 예시를 붙이면 된다. 현재 소속이나 소속 기관의 주소까지 미리 넣지 않아도 뜻은 또렷하다.

어디까지 정할지는 분야에 따라 달라진다. 참고문헌 데이터에서 학회 논문의 발행 월은 항상 알려져 있다고 정하면 더 확실해 보이지만, 실제로는 "1993"처럼 연도만 적힌 기록이 있다. 필요 이상으로 정한 데다 현실과도 맞지 않는 규칙이 된다. 물리량은 이론이 탄탄해서 강하게 정의해도 되는 쪽인데, 그래도 첫 설계가 바로 통과하지는 못했다.

## 물리량 온톨로지의 정합성 문제와 재설계

Gruber는 일부러 허술한 첫 번째 안에서 시작해 원칙에 걸리는 부분을 고쳐 나간다.

![물리량 온톨로지가 v1의 인코딩 편향과 확장성 위반, v2의 정합성 위반을 거쳐 v3에서 함수로 바뀌는 과정](/assets/images/posts/ontology/s02-physical-quantity.jpg)

버전마다 괄호 안의 파란 글씨가 그 설계에서 어긴 원칙이다. v2는 v1의 문제를 풀었지만 새로운 원칙을 어겼다. 출처: [DSBA 세미나 2강](https://www.youtube.com/watch?v=Jo-LC_QRomQ&t=724s)
{: .image-source}

v1은 크기를 `double-float`로, 단위를 정해진 목록으로 제한했다. 하지만 `double-float`는 길이의 성질과 상관없이 컴퓨터가 숫자를 저장하는 방식이다. 목록에 없는 단위를 쓰려면 물리량의 정의부터 고쳐야 하니 확장성에도 걸린다.

v2는 크기와 단위를 독립된 범주(Class)로 떼어 내 새 단위를 추가할 수 있게 했다. 그러나 물리량은 여전히 크기와 단위의 쌍이었다. 피트와 야드는 다른 단위이므로, 정의를 그대로 따라가면 (6, 피트)와 (2, 야드)도 다른 물리량이 된다. 공리끼리는 모순이 없어도 우리가 뜻한 길이와 결론이 어긋나기 때문에 정합성을 어긴 것이다.

v3에서는 크기가 물리량에 붙은 고정값이 아니라, 물리량과 단위를 넣으면 숫자를 돌려주는 함수가 된다. 길이는 하나이고 피트로 물으면 6, 야드로 물으면 2가 나온다. 여기에 길이, 시간 같은 차원(physical-dimension)을 더해 같은 차원끼리만 비교하거나 더할 수 있게 했다.

**정의를 더 촘촘하게 적는 것만으로는 부족하고, 재는 방식과 재려는 대상을 나누어야 했다.** v1과 v2는 숫자와 단위로 적은 표기를 길이 자체로 다뤘고, v3는 어떤 단위로 재든 달라지지 않는 길이를 따로 두었다.

## FAIR 원칙에 따른 URI 설계와 웹 공개

Gruber의 원칙을 지킨 온톨로지도 다른 사람이 열어 볼 수 없으면 공유되지 않는다. FAIR는 찾을 수 있고(Findable), 접근할 수 있고(Accessible), 다른 시스템과 맞물리고(Interoperable), 재사용할 수 있어야(Reusable) 한다는 원칙이다. 원래 데이터를 공개할 때 쓰던 기준인데, Garijo와 Poveda-Villalón은 이를 온톨로지에 적용하는 방법을 정리했다. 설계는 이미 끝났다고 보고 그다음을 다룬다.

### 범주 URI와 버전의 분리

온톨로지의 범주와 속성에는 저마다 URI라는 웹 주소가 붙고, 컴퓨터는 이 주소로 같은 개념인지 구분한다. 그래서 월드컵 온톨로지의 `Player` 주소에 버전을 넣으면, 라벨 하나만 고쳐 1.0.1을 내도 모든 범주의 주소가 바뀐다.

```mermaid
flowchart LR
  A["기존 선수 개체"] --> P1["worldcup/1.0.0#Player"]
  B["새 선수 개체"] --> P2["worldcup/1.0.1#Player"]
  P1 -. "서로 다른 범주" .- P2
```

사람이 보기에는 둘 다 선수지만 컴퓨터에는 다른 범주다. 그래서 기존 개체(Instance)와 새 개체의 연결이 끊길 수 있다. 이강인을 1.0.0의 `Player`로, 손흥민을 1.0.1의 `Player`로 적어 두고 아래 SPARQL을 rdflib 7.6으로 실행하면 손흥민만 나온다.

```sparql
SELECT ?p WHERE { ?p a <https://w3id.org/worldcup/1.0.1#Player> }
```

6피트와 2야드가 갈라졌을 때처럼, 개념과 상관없는 정보가 개념의 정체를 바꿔 버린 셈이다. 두 주소를 `owl:equivalentClass`로 잇고 OWL 추론까지 돌리면 두 선수가 모두 나온다. 다만 버전을 낼 때마다 모든 범주를 이렇게 이어야 하고, 추론을 하지 않는 시스템에서는 여전히 한 명만 보인다.

![버전이 없는 worldcup# 주소를 쓰고 두 선수 개체가 모두 wc:Player를 가리키는 Turtle 코드](/assets/images/posts/ontology/s02-stable-uri.jpg)

prefix 주소에 버전이 없어서 온톨로지를 몇 번 고쳐도 두 선수는 같은 `wc:Player`를 가리킨다. 출처: [DSBA 세미나 2강](https://www.youtube.com/watch?v=Jo-LC_QRomQ&t=1530s)
{: .image-source}

개체와 질의가 모두 이 주소를 쓰면 추론 없이도 두 선수가 나온다. 버전은 온톨로지 전체를 설명하는 메타데이터인 `owl:versionIRI`와 `owl:versionInfo`에 적는다.

```turtle
@prefix owl: <http://www.w3.org/2002/07/owl#> .

<https://w3id.org/worldcup> a owl:Ontology ;
    owl:versionIRI <https://w3id.org/worldcup/1.0.1> ;
    owl:priorVersion <https://w3id.org/worldcup/1.0.0> ;
    owl:versionInfo "1.0.1" .
```

다음 버전을 낼 때는 아래 세 줄만 바뀌고 첫 줄의 주소는 그대로다. 특정 버전이 필요한 사람은 버전 주소로 찾아가고, 개체는 바뀌지 않는 주소에 연결해 둘 수 있다. 서버를 옮길 때도 주소를 지키려면 w3id.org처럼 실제 위치로 넘겨 주는 영구 주소를 쓴다.

### 문서화와 웹 접근

주소가 열려도 `Player`가 은퇴한 선수까지 포함하는지 적혀 있지 않으면 가져다 쓰기 어렵다. 그래서 용어마다 이름(`rdfs:label`)과 정의(`rdfs:comment`)를 붙이고, 온톨로지 자체에는 라이선스와 작성자, 버전 정보를 적는다. `hasPublicationAffiliation`에 정의를 붙였던 것과 같은 일이지만, 이번에는 그 정의가 공개 문서의 재료도 된다. WIDOCO 같은 도구가 이 메타데이터를 읽어 HTML 문서를 만들어 준다.

![접근성에는 HTML과 RDF를 나누어 응답하는 방법이, 검색성에는 prefix와 등록소, JSON-LD를 이용하는 방법이 적힌 슬라이드](/assets/images/posts/ontology/s02-web-access.jpg)

위쪽은 같은 주소에서 사람과 프로그램에 맞는 형식을 주는 방법, 아래쪽은 그 주소를 찾게 하는 방법이다. 출처: [DSBA 세미나 2강](https://www.youtube.com/watch?v=Jo-LC_QRomQ&t=1806s)
{: .image-source}

사람이 브라우저로 URI를 열면 HTML 문서를, 편집기가 같은 URI를 불러오면 Turtle 같은 RDF 파일을 준다. 주소를 하나로 유지하면서 요청에 맞는 형식을 골라 주는 content negotiation이다. Garijo와 Poveda-Villalón이 논문에서 예로 든 온톨로지 주소에 `Accept` 헤더만 바꿔 요청하면 차이가 보인다.

```bash
curl -sI -H 'Accept: text/turtle' https://w3id.org/example/ | grep -iE '^(HTTP|location)'
curl -sI -H 'Accept: text/html' https://w3id.org/example/ | grep -iE '^(HTTP|location)'
```

```text
HTTP/1.1 303 See Other
Location: https://dgarijo.github.io/example/release/1.0.1/ontology.ttl
HTTP/1.1 303 See Other
Location: https://dgarijo.github.io/example/release/1.0.1/index-en.html
```

같은 주소인데 한 번은 Turtle 파일로, 한 번은 HTML 문서로 넘어간다. 303은 요청한 내용을 다른 주소에서 보라는 응답이고, 실제 파일 주소에만 버전 1.0.1이 들어 있다. 제공하지 않는 형식을 요청받으면 엉뚱한 파일을 주는 대신 406으로 거절해야 한다. W3C의 PROV 온톨로지(`https://www.w3.org/ns/prov`)에 JSON-LD(`application/ld+json`)를 요청하면 406이 돌아온다. 서버를 설정하고 나서 이 세 가지 요청을 보내 보면 접근 설정이 맞는지 확인할 수 있다.

주소가 잘 열려도 남들이 그 주소를 알아야 쓸 수 있다. 공개한 뒤에는 분야별 등록소에 먼저 올리고, 마땅한 곳이 없으면 LOV 같은 범용 등록소에 올린다.

이 과정을 묶어 자동화하는 OnToology 같은 도구도 있다. 다만 Git 기반의 CI/CD를 온프레미스 폐쇄망에 구축해야 한다면 무엇으로 대신할 수 있을지, 나는 아직 답을 찾지 못했다.

## 마무리

6피트와 2야드는 단위를 길이의 정의에서 떼어 낸 뒤에야 같은 길이가 되었다. 확실하게 정의한다고 해서 아는 것을 모두 적을 필요는 없었고, 숫자 형식이나 단위 목록처럼 길이와 상관없는 것은 오히려 빼야 했다. 버전 번호를 범주의 주소에서 빼는 이유도 같다.

그래서 정의나 주소에 무언가를 더 넣고 싶을 때는, 그 값이 바뀌면 개념도 달라지는지 먼저 따져 보는 편이 좋다. 개념이 그대로라면 메타데이터나 별도의 범주, 함수로 옮길 수 있다. 다만 얼마나 강하게 정의할지는 분야의 이론이 얼마나 탄탄한지에 달려 있어서, 원칙만으로 정해지지는 않는다.

# Reference

- [[DSBA Study] Ontology & Knowledge Graph 1주차 S02. 전통 구축 방법론 ① 온톨로지 설계 원칙](https://www.youtube.com/watch?v=Jo-LC_QRomQ)
- [Gruber, Toward Principles for the Design of Ontologies Used for Knowledge Sharing (1995)](https://tomgruber.org/writing/onto-design.pdf)
- [Garijo & Poveda-Villalón, Best Practices for Implementing FAIR Vocabularies and Ontologies on the Web (2020)](https://arxiv.org/abs/2003.13084)
- [W3C, OWL 2 Structural Specification: Ontology IRI and Version IRI](https://www.w3.org/TR/owl2-syntax/#Ontology_IRI_and_Version_IRI)
