---
title: "[Kubernetes] Python 개념으로 보는 쿠버네티스"
date: 2026-12-31 10:00:00 +0900
categories: [Kubernetes, concept]
tags: [kubernetes, python, cronjob, microservice]
excerpt: "Python 프로세스 안에서 하던 스케줄링, 초기화, 종료 처리를 쿠버네티스의 무엇이 이어받는지, 어디서부터 코드와 다르게 동작하는지 정리한 글"
summary:
  - "Python이 프로세스 하나 안에서 쓰는 도구를 준다면, 쿠버네티스는 여러 서버에 걸친 프로세스를 다루는 도구를 준다."
  - "클래스와 이미지, 스케줄러와 CronJob처럼 짝을 지어 볼 수 있지만, 보장하는 범위는 서로 다르다."
  - "거의 통째로 옮길 수 있는 일도 있고, 코드와 플랫폼이 나눠 맡아야 하는 일도 있다."
  - "마이크로서비스로 나누면 개발 복잡성이 줄어드는 대신 운영 복잡성을 떠안는다."
---

## replicas를 늘리자 두 번 발송된 리포트

정해진 시간마다 리포트를 보내는 Python 앱이 있다고 하자.
혹시 겹쳐서 실행될까 봐 `threading.Lock`도 걸어 두었다.

```python
lock = threading.Lock()

def daily_report():
    with lock:
        print(now(), socket.gethostname(), "리포트 발송")
```

결과를 빨리 보려고 10초마다 실행하게 해서 pod 하나로 띄우면 한 번씩 잘 나간다.
그런데 `replicas`를 2로 늘리면 같은 시각에 두 번씩 나간다.

```
01:25:50 report-7b87d8b678-7jb82 리포트 발송
01:25:50 report-7b87d8b678-s28jv 리포트 발송
01:26:00 report-7b87d8b678-7jb82 리포트 발송
01:26:00 report-7b87d8b678-s28jv 리포트 발송
```

코드는 한 줄도 바뀌지 않았고 lock도 제대로 동작했다.
종료할 때도 비슷한 일이 생긴다.
`atexit`에 정리 코드를 등록해 두었는데, pod를 지우면 그 코드가 실행되지 않은 채 끝나 버린다.

## 프로세스 안과 밖의 기본 요소

`threading.Lock`은 프로세스 하나 안에서만 통한다.
pod가 두 개면 프로세스도 두 개고, 각자 자기 lock을 잡았으니 서로를 막을 방법이 없다.

Python이 주는 도구는 대부분 이렇게 프로세스 하나를 기준으로 만들어졌다.
쿠버네티스는 비슷한 일을 여러 서버에 떠 있는 프로세스를 대상으로 한다.
『쿠버네티스 패턴』은 Java로 이 둘을 짝지어 보여 주는데, Python으로 바꾸면 이렇게 된다.

| 역할 | Python | 쿠버네티스 |
|---|---|---|
| 동작의 정의 | 클래스 | 컨테이너 이미지 |
| 실행되는 실체 | 인스턴스 | 컨테이너 |
| 시작 전 준비 | `__init__` | init container |
| 종료 전 정리 | `atexit`, signal handler | `preStop` hook |
| 한 번 하고 끝나는 병렬 작업 | `ProcessPoolExecutor` | Job |
| 주기적인 실행 | APScheduler, Celery beat | CronJob |
| 설정 읽기 | `os.environ` | ConfigMap, Secret |

이미지 하나로 컨테이너를 여러 개 띄우는 건 클래스 하나로 인스턴스를 여러 개 만드는 것과 닮았다.
이미 있는 이미지를 `FROM`으로 가져와 필요한 것만 더하는 건 상속과 비슷하다.
처음 보는 리소스가 무슨 일을 하는지 짐작하기에는 꽤 쓸 만한 표다.

## 대응 관계가 어긋나는 지점

하지만 짝이 있다고 해서 바꿔 끼울 수 있는 건 아니다.
짝마다 플랫폼이 어디까지 가져가는지가 다르다.

### CronJob으로 옮길 수 있는 스케줄링

주기적인 실행은 거의 통째로 옮길 수 있다.
앱에서 스케줄러를 빼고, 한 번 실행하고 끝나는 스크립트만 남기면 된다.

```yaml
apiVersion: batch/v1
kind: CronJob
metadata:
  name: report
spec:
  schedule: "0 9 * * *"
  timeZone: Asia/Seoul
  concurrencyPolicy: Forbid
  jobTemplate:
    spec:
      template:
        spec:
          restartPolicy: Never
          containers:
            - name: report
              image: report:1.0
              command: ["python", "report.py"]
```

언제 실행할지는 이제 앱 밖에 있으니, 앱의 `replicas`를 몇 개로 늘려도 리포트의 실행 횟수와는 상관이 없다.
스케줄러를 앱에 둔 채 `replicas`를 1로 고정하는 방법은 생각보다 약하다.
Deployment는 기본 설정에서 새 pod를 먼저 띄우고 기존 pod를 내리기 때문에, 배포하는 동안에는 두 개가 같이 떠 있을 수 있다.

그렇다고 CronJob이 정확히 한 번을 보장하지는 않는다.
공식 문서는 드물게 Job이 두 개 만들어지거나 하나도 만들어지지 않을 수 있다고 적고, 여러 번 실행돼도 괜찮은 작업으로 만들라고 한다.
한 번만 만들어진 Job도 중간에 실패하면 pod를 새로 띄워 다시 시도한다.
**실행 시점은 플랫폼에 넘길 수 있어도, 두 번 실행됐을 때 리포트가 두 번 나가지 않게 하는 일은 코드에 남는다.**

`threading.Lock`이 프로세스 안에서 하던 일은 모든 pod가 함께 보는 DB에 맡길 수 있다.
리포트 날짜를 기본 키로 둔 `report_log` 테이블을 만들고, 발송하기 전에 그 날짜를 넣어 본다.

```python
# 날짜를 넘기면 그 날짜를, 없으면 오늘 날짜를 쓴다
report_date = (date.fromisoformat(sys.argv[1]) if len(sys.argv) > 1
               else datetime.now(ZoneInfo("Asia/Seoul")).date())
with psycopg.connect(os.environ["DATABASE_URL"]) as conn:
    cur = conn.execute(
        "INSERT INTO report_log (report_date) VALUES (%s) ON CONFLICT DO NOTHING",
        (report_date,),
    )
    if cur.rowcount == 0:
        print(report_date, "이미 처리한 날짜라 건너뜀")
        sys.exit(0)
    send_report(report_date)
```

같은 날짜로 두 프로세스를 동시에 실행하면 하나만 발송한다.

```
2026-12-30 리포트 발송
2026-12-30 이미 처리한 날짜라 건너뜀
```

나중에 온 쪽은 먼저 넣은 쪽의 트랜잭션이 끝날 때까지 기다렸다가 건너뛴다.
발송하다가 오류가 나면 넣은 날짜도 함께 롤백되므로 다음 실행이 다시 발송할 수 있다.

그래도 메일을 보낸 직후 커밋하기 전에 pod가 죽으면 기록이 남지 않아 한 번 더 나간다.
메일 발송은 DB 트랜잭션으로 묶을 수 없기 때문이다.
발송 서비스가 중복 방지 키를 받는다면 리포트 날짜를 키로 넘겨서 막고, 받지 않는다면 두 번 가는 쪽과 빠지는 쪽 가운데 무엇이 나은지 골라야 한다.
빠지는 편이 낫다면 발송하기 전에 커밋한다.

### 코드와 나눠 맡는 종료 처리

종료 처리는 한쪽으로 다 옮길 수 없다.
쿠버네티스는 pod를 지울 때 컨테이너의 1번 프로세스에 SIGTERM을 보내고, 기본 30초를 기다린 뒤 강제로 끝낸다.
그런데 `atexit`은 Python이 정상적으로 끝날 때 실행되는 기능이라 SIGTERM만으로는 불리지 않는다.
게다가 1번 프로세스는 handler를 등록하지 않은 SIGTERM을 무시한다.
`atexit`만 등록한 pod를 지우면 32초가 걸리고, 정리 코드는 끝내 실행되지 않는다.

SIGTERM을 정상 종료로 바꿔 주는 한 줄이 필요하다.

```python
signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
```

이 줄을 넣은 pod는 1초 만에 지워졌고, 같은 코드를 컨테이너로 띄워 SIGTERM을 보내면 `atexit`에 등록한 함수도 실행된다.
uvicorn이나 gunicorn은 SIGTERM을 직접 처리하기 때문에 이 줄이 없어도 30초를 다 채우지 않고 끝난다.
다만 uvicorn은 1번 프로세스가 아닐 때 `atexit`을 실행하지 않고 끝나기도 해서(0.58.0에서 확인했다), 정리 코드는 `atexit`보다 lifespan의 종료 단계에 두는 편이 안전하다.

시작할 때도 마찬가지다.
DB가 뜰 때까지 기다리는 일은 init container에 맡겨도, 커넥션 풀을 만드는 일은 여전히 앱의 몫이다.
init container는 별도의 프로세스라 거기서 만든 Python 객체를 앱에 넘겨줄 수 없기 때문이다.

## 개발 복잡성과 맞바꾼 운영 복잡성

프로세스 하나로 충분했다면 `threading.Lock`과 `atexit`으로도 별문제가 없었을 것이다.
도구를 바꿔야 했던 건 같은 앱을 여러 개 띄웠기 때문이다.

마이크로서비스는 여기에 더해 앱을 기능별로도 나눈다.
서비스를 작게 나누면 하나하나는 이해하고 고치기 쉬워진다.
대신 함수 호출이던 것이 네트워크 호출이 되고, 배포하고 지켜봐야 할 대상이 늘어난다.
『쿠버네티스 패턴』은 이걸 개발 복잡성을 내주고 운영 복잡성을 받는 거래로 설명한다.
쿠버네티스는 그렇게 늘어난 운영 작업을 자동화한다.

하지만 자동화되는 건 컨테이너 바깥쪽이다.
같은 책에는 컨테이너에 넣은 게 모두 쓰레기라면 대규모 분산 쓰레기를 얻을 뿐이라는 말도 나온다.
**두 번 실행되면 안 되는 작업을 그대로 컨테이너에 담으면, 쿠버네티스는 그 작업을 여러 서버에서 성실하게 반복한다.**

## 마무리

리포트가 두 번 나간 건 프로세스 하나를 기준으로 짠 코드를 두 개로 늘렸기 때문이다.
표에서 짝지은 둘은 하는 일이 닮았지만, 통하는 범위가 프로세스 안이냐 밖이냐에서 갈린다.

코드에 둘지 플랫폼에 맡길지는 프로세스가 두 개로 늘거나 중간에 죽었을 때를 떠올려 보면 정하기 쉽다.
언제 띄우고 몇 개를 유지할지처럼 프로세스 바깥에서 정해야 하는 일은 쿠버네티스에 맡긴다.
두 번 실행돼도 결과가 같게 하고, 신호를 받았을 때 하던 일을 마무리하는 건 코드가 해야 한다.

---

# Reference

- [Kubernetes Docs: CronJob](https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/)
- [Kubernetes Docs: Jobs](https://kubernetes.io/docs/concepts/workloads/controllers/job/)
- [PostgreSQL: INSERT](https://www.postgresql.org/docs/17/sql-insert.html)
- [Kubernetes Docs: Container Lifecycle Hooks](https://kubernetes.io/docs/concepts/containers/container-lifecycle-hooks/)
- [Kubernetes Docs: Init Containers](https://kubernetes.io/docs/concepts/workloads/pods/init-containers/)
- [Python Docs: atexit](https://docs.python.org/3/library/atexit.html)
- [Python Docs: signal](https://docs.python.org/3/library/signal.html)
- 빌긴 이브리암, 롤란트 후스, 『쿠버네티스 패턴』, 1장
