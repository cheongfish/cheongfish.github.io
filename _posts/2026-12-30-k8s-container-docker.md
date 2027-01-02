---
title: "[Kubernetes] Container & Docker"
date: 2026-12-30 18:00:00 +0900
categories: [Kubernetes, concept]
tags: [kubernetes, docker, container, oci]
excerpt: "내 컴퓨터에서만 되는 코드를 Docker 이미지로 맞추는 것에서 시작해, 서버가 여러 대일 때 쿠버네티스가 필요해지는 이유까지 정리한 글"
summary:
  - "같은 코드라도 언어 버전이나 라이브러리가 다르면 다른 컴퓨터에서 실패할 수 있다."
  - "Docker 이미지는 코드와 실행 환경을 한 덩어리로 묶고, 컨테이너는 그 이미지로 띄운 격리된 프로세스다."
  - "태그는 나중에 다른 이미지를 가리킬 수 있어서, 똑같은 이미지를 받아야 하면 digest로 지정한다."
  - "이미지는 실행 환경을 맞춰 주지만, 여러 서버에 나눠 띄우고 복구하는 일은 해 주지 않는다. 이 일을 쿠버네티스가 맡는다."
  - "쿠버네티스 1.24에서 빠진 건 Docker Engine을 연결하던 dockershim이고, `docker build`로 만든 이미지는 그대로 쓸 수 있다."
---

## 내 컴퓨터에서만 실행되는 코드

내 컴퓨터에서 잘 돌던 코드가 다른 사람 컴퓨터에서는 실행조차 안 될 때가 있다.
설정 파일을 읽어서 메시지를 출력하는 짧은 코드로도 이런 일이 생긴다.

```python
import tomllib

with open("config.toml", "rb") as f:
    print(tomllib.load(f)["message"])
```

Python 3.12에서는 `hello`가 나오지만, 3.10에서 실행하면 첫 줄에서 멈춘다.

```
Traceback (most recent call last):
  File "/app/app.py", line 1, in <module>
    import tomllib
ModuleNotFoundError: No module named 'tomllib'
```

필요한 버전을 README에 적어 두어도 시간이 지나면 문서와 실제 환경이 달라지기도 한다.
환경을 똑같이 맞춘 뒤에도 서버가 여러 대로 늘어나면, 죽은 컨테이너를 누가 다시 띄울지 같은 문제가 새로 생긴다.

## 실행 환경 차이로 생기는 문제

코드에는 잘못이 없다.
`tomllib`는 Python 3.11에 추가된 표준 라이브러리라서, 3.10이 깔린 컴퓨터에는 없을 뿐이다.
소스코드를 Git으로 똑같이 맞춰도 그 코드를 실행하는 환경까지 같아지지는 않는다.

환경에는 언어 버전만 있는 게 아니라 라이브러리와 운영체제 패키지, 환경 변수도 들어간다.
README에 설치 방법을 적어 두면 어느 정도 맞출 수 있지만, 사람이 따라 하는 방식이라 빠뜨리는 단계가 생긴다.
한 컴퓨터에서 3.10을 쓰는 프로젝트와 3.12를 쓰는 프로젝트를 같이 돌려야 하면 더 번거롭다.

그렇다면 설치 방법을 전달하는 대신, 설치가 끝난 환경을 코드와 함께 전달하면 된다.

## Docker 이미지를 이용한 실행 환경 통일

Docker 이미지는 애플리케이션을 실행하는 데 필요한 파일을 한 덩어리로 묶은 것이다.
무엇을 묶을지는 Dockerfile에 적는다.

```dockerfile
FROM python:3.12-slim
WORKDIR /app
COPY app.py config.toml ./
CMD ["python", "app.py"]
```

첫 줄에서 Python 3.12가 들어 있는 이미지를 가져오고, 그 위에 코드와 설정 파일을 얹은 뒤, 실행할 명령을 정해 둔다.
이걸 빌드해서 실행하면 내 컴퓨터에 어떤 버전의 Python이 깔려 있는지는 상관이 없어진다. 아예 없어도 된다.

```bash
$ docker build -t hello:1.0 .
$ docker run --rm hello:1.0
hello
```

이미지는 한 번 만들면 바뀌지 않는다.
그래서 registry에 올려 두면 동료의 컴퓨터와 CI, 운영 서버가 같은 이미지를 받아서 실행할 수 있다.
**사람이 문서를 보고 맞추던 실행 환경을 이제는 파일처럼 만들어서 주고받는다.**

다만 이미지가 모든 차이를 없애 주지는 않는다.
CPU 아키텍처가 다르면 거기에 맞는 이미지가 따로 필요하고, 개발용 DB 주소처럼 환경마다 달라야 하는 값은 이미지에 넣지 않고 실행할 때 밖에서 넣어 준다.

### 태그와 digest의 차이

이미지는 바뀌지 않아도 `1.0` 같은 태그는 나중에 다른 이미지를 가리킬 수 있다.
`hello:1.0`을 registry에 올린 뒤 `config.toml`의 메시지를 `hello v2`로 고치고, 같은 태그로 다시 빌드해서 올리면 이렇게 된다.

```bash
$ docker push localhost:5055/hello:1.0     # 처음 올린 이미지
1.0: digest: sha256:f120989b8324...
$ docker push localhost:5055/hello:1.0     # 메시지를 고쳐 다시 올린 이미지
1.0: digest: sha256:c750465bf131...

$ docker run --rm localhost:5055/hello:1.0
hello v2
$ docker run --rm localhost:5055/hello@sha256:f120989b8324...
hello
```

digest는 이미지 내용으로 계산한 해시값이라 내용이 달라지면 값도 달라진다.
그래서 digest로 지정하면 처음 올린 이미지가 그대로 실행되지만, 태그로 지정하면 언제 받았는지에 따라 다른 코드가 실행될 수 있다.

쿠버네티스에서는 이 차이가 서버마다 다르게 나타날 수도 있다.
`latest`가 아닌 태그를 쓰고 `imagePullPolicy`를 따로 적지 않으면, 쿠버네티스는 서버에 이미 있는 이미지를 다시 받지 않는다.
이 상태에서 `1.0`을 덮어쓰면 예전에 받아 둔 서버는 옛 코드를, 처음 받는 서버는 새 코드를 실행하게 된다.
**배포할 때마다 새 태그를 붙이고, 반드시 같은 이미지여야 하는 곳은 digest로 지정한다.**

Dockerfile의 `FROM python:3.12-slim`도 태그라서 다음 달에 다시 빌드하면 바탕 이미지가 달라질 수 있다.
여기도 digest로 고정할 수 있지만, 그러면 바탕 이미지에 나온 보안 수정까지 따라오지 않는다.
그래서 고정하기로 했다면 Dependabot 같은 도구로 digest를 주기적으로 올려 준다.

## 격리된 프로세스로서의 Container

이미지가 실행할 파일의 묶음이라면, 컨테이너는 그 이미지로 띄운 프로세스다.
같은 이미지로 컨테이너를 여러 개 띄울 수 있고, 각자 자기 파일 시스템을 갖기 때문에 한 컨테이너에서 파일을 바꿔도 다른 컨테이너에는 보이지 않는다.

컨테이너 안에 운영체제가 통째로 들어 있다고 생각하기 쉽지만, 커널은 호스트의 것을 같이 쓴다.
호스트와 컨테이너에서 각각 커널 버전을 찍어 보면 같은 값이 나온다.

```bash
$ uname -r
6.6.87.2-microsoft-standard-WSL2
$ docker run --rm hello:1.0 uname -r
6.6.87.2-microsoft-standard-WSL2
```

이렇게 커널을 같이 쓰면서도 따로 떨어진 것처럼 보이게 하는 건 리눅스 커널의 기능이다.
namespace는 프로세스가 볼 수 있는 범위를 나누고, cgroup은 쓸 수 있는 CPU와 메모리의 양을 제한한다.
컨테이너 안에서는 애플리케이션이 1번 프로세스로 보이지만, 호스트에서 보면 여러 프로세스 중 하나일 뿐이다.

cgroup의 제한은 메모리를 64MB로 묶은 컨테이너에서 200MB를 할당해 보면 드러난다.

{% raw %}
```bash
$ docker run --name oom --memory 64m hello:1.0 \
    python -c "b = bytearray(200 * 1024 * 1024); print('ok')"
$ docker inspect --format '{{.State.OOMKilled}} {{.State.ExitCode}}' oom
true 137
```
{% endraw %}

제한이 없으면 같은 코드가 `ok`를 출력하지만, 여기서는 커널이 프로세스를 강제로 종료해서 아무것도 나오지 않는다.
종료 코드 137은 128에 SIGKILL의 번호 9를 더한 값이다.
컨테이너가 조용히 죽었는데 종료 코드가 137이라면 메모리 제한부터 확인해 볼 만하다.

이런 격리 기술은 Docker가 나오기 전부터 리눅스에 있었다.
Docker는 여기에 이미지를 만들고, 주고받고, 실행하는 방법을 붙여서 컨테이너를 널리 쓰이게 했다.

## 여러 서버에서의 컨테이너 운영

이제 어디서든 같은 환경으로 실행할 수 있다.
서버가 한 대라면 `docker run`이나 Docker Compose로도 꽤 오래 버틸 수 있다.
하지만 서버가 여러 대로 늘어나면 이미지가 답해 주지 않는 질문이 생긴다.

- 컨테이너 10개를 서버 3대 중 어디에 띄울까?
- 서버 한 대가 죽으면 거기 있던 컨테이너는 누가 다른 서버에 다시 띄울까?
- 컨테이너가 옮겨 다니면 주소가 바뀌는데, 다른 서비스는 어떻게 찾아갈까?
- 요청을 끊지 않고 새 버전으로 바꾸려면 어떤 순서로 교체해야 할까?

이걸 사람이 서버마다 접속해서 처리하면, 실행 환경을 README로 맞추던 때와 비슷한 문제가 운영에서 다시 생긴다.
쿠버네티스는 이 일을 맡는다.
어떤 이미지를 몇 개 띄울지 적어 두면 서버를 골라 배치하고, 죽은 컨테이너를 다시 띄우고, 바뀐 주소를 대신 찾아 준다.
**Docker가 하나의 컨테이너를 어디서나 똑같이 실행하게 해 준다면, 쿠버네티스는 여러 컨테이너를 여러 서버에서 계속 돌아가게 한다.**

### Docker 이미지와 Container Runtime

쿠버네티스가 컨테이너를 직접 실행하지는 않고, 서버마다 깔린 container runtime에 맡긴다.
초기에는 Docker Engine만 쓸 수 있었는데, 이후 CRI(Container Runtime Interface)라는 표준을 만들어 containerd나 CRI-O 같은 runtime도 쓸 수 있게 했다.
Docker Engine은 CRI를 구현하지 않아서 dockershim이라는 연결 코드를 쿠버네티스 안에 따로 두었고, 이 코드가 1.24에서 제거됐다.

"쿠버네티스가 Docker를 버렸다"는 말은 여기서 나왔는데, 빠진 건 Docker Engine을 연결하던 코드지 Docker로 만든 이미지가 아니다.
이미지의 형식은 OCI(Open Container Initiative)라는 표준으로 정해져 있어서, `docker build`로 만든 이미지를 containerd도 그대로 실행한다.
개발할 때 Docker로 빌드하고 운영은 containerd를 쓰는 쿠버네티스에서 해도 문제가 없다.

## 마무리

내 컴퓨터에서만 되던 코드는 실행 환경까지 이미지로 묶으면 다른 컴퓨터에서도 똑같이 실행된다.
하지만 이미지가 맞춰 주는 건 컨테이너 하나의 실행 환경까지라서, 어디에 몇 개를 띄우고 죽으면 어떻게 할지는 따로 정해야 한다.

그렇다고 컨테이너를 쓰면 무조건 쿠버네티스까지 가야 하는 건 아니다.
서버 한 대로 충분하고 잠깐의 중단을 감당할 수 있다면 Docker만으로도 된다.
서버가 여러 대로 늘어나 배치와 복구를 사람이 챙기기 어려워질 때가 쿠버네티스를 고민할 시점이다.

---

# Reference

- [Docker Docs: What is a container?](https://docs.docker.com/learn/content/what-is-a-container/)
- [Docker Docs: Docker Engine security](https://docs.docker.com/engine/security/)
- [Docker Docs: Building best practices](https://docs.docker.com/build/building/best-practices/)
- [Docker Docs: docker image pull](https://docs.docker.com/reference/cli/docker/image/pull/)
- [Docker Docs: Resource constraints](https://docs.docker.com/engine/containers/resource_constraints/)
- [Docker Docs: Multi-platform builds](https://docs.docker.com/build/building/multi-platform/)
- [Kubernetes Docs: Overview](https://kubernetes.io/docs/concepts/overview/)
- [Kubernetes Docs: Images](https://kubernetes.io/docs/concepts/containers/images/)
- [Kubernetes Blog: Updated: Dockershim Removal FAQ](https://kubernetes.io/blog/2022/02/17/dockershim-faq/)
- [Open Container Initiative: About](https://opencontainers.org/about/overview/)
- [Python Docs: tomllib](https://docs.python.org/3/library/tomllib.html)
