---
title: "[SW Architecture] 모듈성"
date: 2026-12-27 20:46:08 +0900
categories: [sa-design, study]
tags: [software-architecture, modularity, cohesion, coupling, archunit]
excerpt: "무엇을 기준으로 나누고, 잘 나눴는지 어떻게 판단하고, 경계를 어떻게 지킬지에 대한 정리"
summary:
  - "모듈성은 한 구성 요소의 변경이 다른 구성 요소에 미치는 영향을 제한하는 능력이다."
  - "바뀔 수 있는 설계 결정을 모듈 안에 숨기고, 바깥에는 쉽게 바뀌지 않는 인터페이스만 노출한다."
  - "응집도는 경계 안에 무엇을 모을지, 결합도는 경계 밖과 어떻게 이을지를 보는 기준이고, 변경 요청을 던져 보면 잘 나눴는지 드러난다."
  - "경계는 재사용과 편의로 조금씩 무너지므로 ArchUnit 같은 도구로 규칙을 테스트로 만들어 지킨다."
header:
  teaser: /assets/images/posts/software-architecture/course-thumbnail.png
---

## 손대기 어려워진 common 모듈

시스템을 여러 모듈로 나눠 두었는데도 하나를 바꾸면 다른 모듈까지 줄줄이 고쳐야 할 때가 있다.
모듈성(Modularity)은 한 구성 요소의 변경이 다른 구성 요소에 미치는 영향을 제한하는 능력이고, [ISO/IEC 25010:2023](/sa-iso-25010/)에서는 유지보수성의 하위 특성이다.

두 곳 이상에서 쓰는 코드를 common으로 옮기는 건 재사용이라는 좋은 의도로 시작한다.
하지만 이렇게 커진 common은 조금만 고쳐도 의존하는 모듈 전체를 살펴야 할 수 있다.
모듈 사이의 직접 호출을 이벤트로 바꿔도 결합이 꼭 줄어들지는 않는다.

## PG사 응답 변경과 숨겨야 할 결정

온라인 쇼핑몰에 PG사(결제대행사)가 3개월 뒤 결제 API 응답의 필드 이름과 구조가 바뀐다고 공지했다. 그런데 주문, 환불, 정산, 고객 문의 네 모듈이 PG사 응답을 각자 직접 해석하고 있어서 네 곳을 모두 고쳐야 한다. (가상 사례)

지금까지 아무 문제 없이 돌아가던 시스템이라도 어떻게 나눴느냐에 따라 고칠 범위가 달라진다. 기능을 잘게 나눴다고 좋은 설계가 되지는 않고, 잘 나눴는지는 변경 요청이 들어왔을 때 드러난다.

그래서 모듈을 나눌 때는 세 가지를 묻게 된다.

1. 무엇을 기준으로 나누나
2. 잘 나눴는지 어떻게 판단하나
3. 나눈 경계를 어떻게 지키나

첫 번째 질문에는 정보 은닉이 답이 된다.
David L. Parnas는 1972년 논문에서 정보 은닉을 제시하면서 KWIC(Key Word In Context) 색인 프로그램을 두 방식으로 나눠 비교했다.
KWIC는 문장의 단어를 한 칸씩 돌린 문장들을 만들어 정렬하는 프로그램이다. 예를 들어 "모듈 설계 원칙"에서 "설계 원칙 모듈", "원칙 모듈 설계"를 만들어 두면 어느 단어로든 찾을 수 있다.

![처리 순서로 나누면 네 모듈이 메모리를 직접 읽고 쓰고, 바뀔 수 있는 결정으로 나누면 문장 저장 모듈이 저장 방식을 숨긴다](/assets/images/posts/software-architecture/modularity-01.png)

출처: [인프런 「AI 시대, 개발자여 아키텍트로 오라!」](https://www.inflearn.com/course/in-the-age-of-ai-dev) (코딩하는기술사)
{: .image-source}

처리 순서대로 나누면 네 모듈이 문장 저장 방식을 다 알고 있어서, 데이터가 커져 디스크에 저장하거나 메모리를 아끼려고 압축하기로 하면 네 모듈을 모두 고친다. 반면 저장 방식을 문장 저장 모듈 안에 숨기고 읽기·쓰기 함수만 노출하면 그 모듈만 고치면 된다.
두 방식은 똑같이 동작하고, 차이는 변경이 들어왔을 때 나타난다. 이 차이는 모듈 개수보다 나누는 기준에서 나온다. (원 논문의 비교를 단순화했다.)

Parnas의 조언은 결정하기 까다롭거나 바뀔 가능성이 큰 설계 결정의 목록에서 시작해, 각 모듈이 그 결정을 다른 모듈로부터 숨기도록 설계하라는 것이다. 바깥에는 인터페이스, 즉 약속만 노출한다.
까다로운 결정은 다루는 데 전문 지식이 필요하거나, 처음에 제대로 정하기 어려워 나중에 바꿀 가능성이 있는 결정을 말한다. 이런 결정이 모듈 안에 있으면 그 모듈을 쓰는 개발자는 복잡한 내용을 몰라도 된다.
Parnas가 모듈화에서 기대한 효과도 변경에 그치지 않는다. 팀끼리 소통을 많이 하지 않아도 모듈을 따로 개발할 수 있고, 시스템을 한 모듈씩 나눠 이해할 수 있다는 점도 함께 꼽았다.

쇼핑몰에서는 이런 결정을 숨길 수 있다.

- 테이블 구조, 파일 형식 같은 데이터 저장 방식은 숨기고 "주문을 저장해 줘", "주문을 찾아 줘"를 노출한다.
- PG사 응답, 기관 연계 전문 같은 외부 연동 형식은 숨기고 우리 쪽 '결제 결과' 모델을 노출한다.
- 할인 정책, 수수료 계산 같은 계산 규칙은 숨기고 "결제 금액을 계산해 줘"를 노출한다.
- 메시지 큐 제품, 캐시 같은 기술 선택은 숨기고 "이벤트를 발행해 줘"를 노출한다.

인터페이스가 자주 바뀐다면 숨겨야 할 결정이 밖으로 새고 있지 않은지 의심해 본다.

## 응집도와 결합도

응집도(cohesion)는 경계 안에 무엇을 모을지, 결합도(coupling)는 경계 밖과 어떻게 이을지를 보는 기준이다.

응집도가 높고 결합도가 낮은 상태가 목표이고, 이때 변경이 경계 안에서 끝난다. 반면 응집도가 높아도 결합도가 높으면 안은 잘 모였지만 하나가 바뀔 때 줄줄이 바뀌는 얽힌 모듈이 된다.
둘 다 낮으면 서로 덜 얽혀 있지만 어디를 고칠지 찾기 어려운 잡동사니 모듈이고, 응집도가 낮은데 결합도까지 높으면 경계가 사실상 없어서 어디를 고쳐도 어디로 퍼질지 모른다.

모듈끼리 협력해야 시스템이 돌아가므로 결합을 없앨 수는 없고, iSAQB의 표현대로 느슨하지만 기능상 충분한 결합을 목표로 한다.

### 같은 이유로 바뀌는 것끼리 모으는 응집도

하나의 기능을 위해, 또는 같은 데이터를 이어서 다루기 위해 묶었다면 응집도가 높다. 할인 금액 계산만 맡은 `DiscountCalculator`가 그렇다.
실행 순서나 실행 시점이 같아서 묶으면 중간이고, '야간 배치'라는 이유로 정산, 메일 발송, 로그 정리를 한 클래스에 넣은 경우가 그렇다. 비슷해 보여서, 또는 별 관계없이 묶으면 낮고, 문자열·날짜·파일 처리에 주문 금액 계산까지 담긴 `CommonUtil`이 여기에 들어간다.

야간 배치 클래스는 정산 규칙이 바뀌어도, 메일 문구가 바뀌어도 고쳐야 한다. 밤에 돈다는 점만 같고 바뀌는 이유가 저마다 다르기 때문이다.
공통 유틸리티가 모두 나쁘지는 않아서, 날짜 처리 한 가지 목적으로 모은 `DateUtils`는 응집도가 높을 수 있다.

### 무엇에 의존하는지 보는 결합도

몇 개와 연결됐는지만 세지 말고 무엇에 의존하는지를 본다.

| 의존 대상 | 예 | 변경 영향 |
| --- | --- | --- |
| 다른 모듈의 내부 구현 | 주문 모듈이 결제 모듈의 내부 클래스와 필드를 직접 사용 | 결제 내부를 고칠 때마다 주문도 함께 수정 |
| 같은 DB 테이블 구조 | 주문, 정산, 통계가 결제 테이블을 각자 직접 조회 | 컬럼 하나를 바꾸면 영향이 여러 모듈로 번진다 |
| 실행 순서, 타이밍 | "정산 배치는 주문 마감 배치가 끝난 뒤에 돈다"는 가정 | 순서가 바뀌거나 늦어지면 결과가 틀어진다 |
| 공개된 인터페이스, 이벤트 계약 | 결제 모듈이 노출한 API나 '결제 완료' 이벤트만 사용 | 내부 변경은 막아 준다. 계약 자체에는 여전히 의존한다 |

네 번째가 지향할 형태다. DB 테이블 공유와 실행 순서 의존은 코드에서 잘 드러나지 않아 놓치기 쉽다.
다만 직접 호출을 이벤트나 메시지로 바꿔도 상대가 보내는 데이터의 의미와 형식에는 여전히 의존하니, 근본적인 결합이 꼭 줄어들지는 않는다.

### 숫자로 보는 결합도

![주문, 환불, 정산이 결제에 의존하고 결제가 PG 연동에 의존할 때 불안정성 I는 0.25](/assets/images/posts/software-architecture/modularity-02.png)

출처: [인프런 「AI 시대, 개발자여 아키텍트로 오라!」](https://www.inflearn.com/course/in-the-age-of-ai-dev) (코딩하는기술사)
{: .image-source}

Robert C. Martin의 불안정성(Instability) 지표는 나를 쓰는 모듈 수(Ca)와 내가 쓰는 모듈 수(Ce)로 계산하고, 식은 `I = Ce / (Ca + Ce)`다. 그림의 결제는 주문, 환불, 정산이 쓰니 Ca가 3이고 PG 연동 하나를 쓰니 Ce가 1이라서, 1 / (3 + 1) = 0.25가 된다. 원래는 패키지 경계를 넘는 클래스 단위로 세는데 여기서는 모듈 단위로 단순하게 셌다.

- 0에 가까우면 안정적: 기대는 모듈이 많아 바꾸면 영향받는 곳이 많다.
- 1에 가까우면 불안정: 다른 모듈에 기대고 있어 그쪽 변경에 흔들리기 쉽다. 대신 나를 의존하는 곳이 적어 이 모듈 자체는 비교적 부담 없이 바꿀 수 있다.

처음엔 '안정적'을 좋은 뜻으로 읽기 쉽다. 하지만 여기서 안정은 바꾸기 어렵다는 의미다. 품질 점수가 아니라서 0.25가 0.8보다 좋다고 볼 수 없다. 위층이 기대고 있어 함부로 못 바꾸는 기둥이 안정적인 쪽이고, 쉽게 바꾸지만 벽 공사가 생기면 다시 발라야 하는 벽지가 불안정한 쪽이다.
I가 낮은 모듈일수록 바뀔 결정은 안에 숨기고 인터페이스는 쉽게 바뀌지 않게 설계한다.

## 변경 요청을 이용한 경계 점검

잘 나눴는지 보려면 "PG사 결제 API 응답 형식이 바뀐다"는 변경 요청을 설계에 던져 보면 된다.

1. 어디까지 퍼지나: 변경이 닿는 모듈의 범위
2. 바뀔 이유가 없는 곳까지 바뀌나: 외부 형식 때문에 업무 로직이 바뀌지 않는가
3. 고치고 확인하는 데 얼마나 드나: 몇 팀이 움직이고 무엇을 다시 테스트하나

**고치는 모듈 수가 적을수록 무조건 좋은 건 아니고, 그 변경과 관계있는 곳만 고치면 되는지를 본다.** 처음의 쇼핑몰은 이 질문을 통과하지 못하니 경계를 다시 긋는다.

![네 모듈이 PG사 응답을 직접 해석하던 구조를, PG 연동 어댑터가 결제 결과 모델로 변환하는 구조로 바꾼다](/assets/images/posts/software-architecture/modularity-03.png)

출처: [인프런 「AI 시대, 개발자여 아키텍트로 오라!」](https://www.inflearn.com/course/in-the-age-of-ai-dev) (코딩하는기술사)
{: .image-source}

PG사 응답 형식은 우리가 정할 수 없고 바뀌니 숨길 결정이다. 그래서 결제 성공 여부, 승인 금액, 실패 이유처럼 업무에 필요한 것만 담은 '결제 결과' 모델을 만들고, 응답 해석은 PG 연동 어댑터 한곳에 맡긴다. 그러면 형식이 바뀌어도 어댑터만 고치면 된다.

```java
// com.shop.pg: 업무 모듈이 쓰는 약속
public record PaymentResult(boolean approved, long approvedAmount, String failureReason) {}

// com.shop.pg: PG사 응답을 아는 유일한 곳
public class PgAdapter {
    PaymentResult toResult(PgResponse r) {
        boolean approved = "0000".equals(r.resultCode());
        return new PaymentResult(approved,
            approved ? r.amt() : 0,
            approved ? null : r.resultMsg());
    }
}
```

두 구조를 작은 예제로 만들어 `PgResponse`의 `resultCode`와 `amt` 필드 이름을 바꾸고 컴파일해 보면 차이가 드러난다. 직접 해석하던 구조에서는 `OrderService`, `RefundService`, `SettlementService`, `InquiryService` 네 파일에서 오류가 나고, 어댑터를 둔 구조에서는 `PgAdapter` 한 파일에서만 난다.

필드 이름은 컴파일러가 잡아 주지만, 성공 코드가 `0000`에서 다른 값으로 바뀌면 컴파일은 그대로 된다. 이런 변경은 PG사가 준 응답 예시로 어댑터를 테스트해야 드러나는데, 해석하는 곳이 하나라서 테스트도 한 곳에만 두면 된다.

대신 변환 코드와 관리할 모델이 하나씩 더 생긴다. 외부 형식을 쓰는 곳이 한 곳뿐이고 바뀔 위험도 낮다면 과할 수 있다.

## 경계의 붕괴와 자동 검사

경계는 이런 말에서 시작해 무너진다.

| 구조 | 시작하는 말 | 생기는 문제 | 신호 |
| --- | --- | --- | --- |
| 비대해진 common | "두 곳 이상에서 쓰면 일단 common으로" | 유틸리티만 있던 곳에 업무 로직까지 흘러든다 | common 안에서 업무 용어가 보인다 |
| 업무끼리 공유하는 DAO | "이미 만든 조회 쿼리니까 가져다 쓰자" | 한 업무의 테이블 구조가 다른 업무에 드러난다 | 한 DAO를 여러 업무 패키지가 가져다 쓴다 |
| 순환 의존 | "급하니까 반대쪽도 잠깐 호출하자" | 따로 바꾸고 테스트하고 배포하기 어려워진다 | A → B → A로 이어지는 의존 |

셋 다 재사용이나 편의라는 좋은 의도로 시작한다. common은 기대는 모듈이 많아 불안정성 I가 아주 낮은 모듈이라, 조금만 고쳐도 의존하는 모듈 전체의 영향을 살펴야 할 수 있다.

### 도구를 이용한 경계 검사

경계를 잘 그어도 몇 달 뒤 급한 요구가 들어오면 주문 모듈에서 PG 응답을 바로 쓰는 코드가 들어올 수 있다. 코드 리뷰에서 매번 잡아내기는 어려우니 검사를 자동화한다.

먼저 jdeps로 지금의 의존을 확인한다. `-e`로 우리 패키지만 골라 보면 앞의 예제는 경계를 나누기 전에 이렇게 나온다.

```text
$ jdeps -verbose:package -e "com\.shop\..*" shop.jar
   com.shop.inquiry      -> com.shop.pg.external    shop.jar
   com.shop.order        -> com.shop.pg.external    shop.jar
   com.shop.refund       -> com.shop.pg.external    shop.jar
   com.shop.settlement   -> com.shop.pg.external    shop.jar
```

어댑터를 둔 뒤에는 `com.shop.pg.external`을 쓰는 패키지가 `com.shop.pg` 하나로 줄어든다.

```text
   com.shop.inquiry      -> com.shop.pg             shop.jar
   com.shop.order        -> com.shop.pg             shop.jar
   com.shop.pg           -> com.shop.pg.external    shop.jar
   com.shop.refund       -> com.shop.pg             shop.jar
   com.shop.settlement   -> com.shop.pg             shop.jar
```

그다음 ArchUnit으로 경계 규칙을 테스트로 만든다.

```java
@AnalyzeClasses(packages = "com.shop")
class ArchitectureTest {
    // 업무 모듈은 PG사 응답 형식을 모른다
    @ArchTest static final ArchRule businessHidesPgFormat =
        noClasses().that().resideInAnyPackage(
                "..order..", "..refund..", "..settlement..", "..inquiry..")
            .should().dependOnClassesThat()
            .resideInAPackage("..pg.external..");

    // 모듈 사이에 순환 의존이 없다
    @ArchTest static final ArchRule noCycles =
        slices().matching("com.shop.(*)..").should().beFreeOfCycles();
}
```

빌드할 때마다 검사해서 규칙을 어기면 빌드가 실패한다. 경계를 나누기 전의 예제에 이 테스트를 돌리면 어느 파일의 몇 번째 줄이 규칙을 어겼는지까지 나온다.

```text
Rule 'no classes that reside in any package ['..order..', ...] should depend on
classes that reside in a package '..pg.external..'' was violated (12 times):
Method <com.shop.order.OrderService.paid(com.shop.pg.external.PgResponse)> calls method
  <com.shop.pg.external.PgResponse.resultCode()> in (OrderService.java:4)
...
```

이미 위반이 수백 건 쌓인 프로젝트라면 규칙을 넣는 순간 빌드가 계속 깨진다. 이때는 규칙을 `FreezingArchRule.freeze(...)`로 감싸서 지금의 위반은 기록해 두고 새로 생긴 위반만 실패시킨 뒤, 기존 위반을 조금씩 줄여 간다.

.NET에는 NetArchTest, JavaScript·TypeScript에는 dependency-cruiser가 비슷한 역할을 하고, 멀티 모듈 빌드로 컴파일 단계에서 막을 수도 있다.
다만 이런 도구는 코드 수준의 의존만 보니, DB 테이블 공유나 실행 순서 같은 결합은 설계 리뷰로 함께 확인한다.

## 마무리

처음의 쇼핑몰이 네 모듈을 모두 고쳐야 했던 건 PG사 응답 형식이라는 바뀔 결정이 밖으로 드러나 있었기 때문이다. 세 질문에 답하면, 바뀔 수 있는 결정을 기준으로 나누고, 변경 요청을 던져서 잘 나눴는지 판단하고, 경계 규칙은 테스트로 만들어 지킨다.

다만 경계를 나누면 변환 코드와 관리할 모델도 늘어난다. 외부 형식을 쓰는 곳이 한 곳뿐이고 바뀔 위험도 낮다면 과할 수 있다.

---

# Reference

- [인프런: AI 시대, 개발자여 아키텍트로 오라!](https://www.inflearn.com/course/in-the-age-of-ai-dev)
- [D. L. Parnas: On the Criteria To Be Used in Decomposing Systems into Modules (1972)](https://www.win.tue.nl/~wstomv/edu/2ip30/references/criteria_for_modularization.pdf)
- [Oracle: The jdeps Command](https://docs.oracle.com/en/java/javase/21/docs/specs/man/jdeps.html)
- [ArchUnit: User Guide](https://www.archunit.org/userguide/html/000_Index.html)
