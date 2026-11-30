# Rust로 만드는 CLI 도구 개발 실무 핸드북

## 목적과 독자
- 목적: Rust로 실무 수준의 CLI 도구를 처음부터 배포·운영까지 만드는 데 필요한 결정과 코드 패턴을 한 권에 정리합니다.
- 독자: 다른 언어(Go, Python, Node.js 등)로 CLI를 만들어 본 경험이 있고 Rust는 막 배우기 시작한 개발자. 소유권, Result, 트레이트의 기초는 들어 봤지만 익숙하지는 않다고 가정합니다. 다른 언어와의 비교("Python의 argparse에 해당하는 것" 등)를 짧게 곁들이면 좋습니다.
- 사용 맥락: 읽고 나서 자기 CLI 프로젝트를 cargo로 시작하고, 장마다 나온 크레이트와 패턴을 골라 적용합니다.

## 문체
- 합니다체로 통일 (설명문, 목록, 표 안 문장 모두). "~해요", "~한다" 섞지 않음.
- 호칭: "우리"를 가끔 사용 가능, 독자는 "독자" 또는 생략.
- 장마다 구성: 도입 한두 문단 → 개념과 선택 기준 → 예제 코드(```rust, ```toml, ```sh 등 언어 표시) → "흔한 실수" 소제목(####)과 3~5개 항목 → 다음 장 연결 한 문장.
- 각 섹션 제목은 assemble이 붙이므로 본문 안에서는 `###` 이하 소제목만 씁니다.

## 공통 예제 (모든 장이 같은 예제를 이어 씁니다)
- 예제 도구 이름: `logsift` — 로그 파일(또는 표준 입력)을 읽어 패턴으로 걸러 내고 집계해 출력하는 CLI. 하위 명령 `logsift search <PATTERN> [PATHS...]`, `logsift stats [PATHS...]`, `logsift self-update`.
- 크레이트 구조: 바이너리+라이브러리 혼합. `src/main.rs`(얇은 진입점), `src/lib.rs`, `src/cli.rs`(clap 정의), `src/config.rs`, `src/error.rs`, `src/search.rs`, `src/stats.rs`, `tests/`(통합 테스트).
- 오류 타입 이름: 라이브러리 쪽 `LogsiftError`(thiserror), 바이너리 쪽은 `anyhow::Result`.
- 설정 파일: `logsift.toml`, 우선순위는 기본값 < 설정 파일 < 환경 변수(`LOGSIFT_` 접두어) < 명령줄 인자.

## 용어집
- 크레이트(crate): "상자", "패키지"로 번역하지 않음. Cargo.toml 단위는 "패키지"라고 쓸 수 있으나 기본은 크레이트.
- 하위 명령: "서브커맨드" 대신 "하위 명령"으로 통일 (첫 등장 시 괄호로 subcommand 병기 가능).
- 표준 입력/표준 출력/표준 오류: stdin/stdout/stderr 병기 가능. "표준 에러"라 쓰지 않음.
- 종료 코드: "exit code", "리턴 코드" 대신 "종료 코드".
- derive 매크로, 트레이트, 피처(feature): "특성", "기능 플래그" 대신 피처.
- 크로스 컴파일: 띄어 씀.
- 스냅샷 테스트: insta 크레이트 기준.

## 수치와 사실 규칙
- 크레이트 버전 번호, 벤치마크 수치, 통계, MSRV 같은 구체 숫자는 확신이 없으면 쓰지 않고 쓸 필요가 있으면 "(확인 필요)"로 표시합니다. Cargo.toml 예시의 버전은 `"4"`(clap), `"1"`(anyhow, thiserror 등)처럼 주 버전만 쓰고, 애매하면 `# 버전 확인 필요` 주석을 답니다.
- 존재가 불확실한 API나 플래그는 지어내지 않습니다.

## 분량
- 전체 목표 40,000자 (섹션 합 약 40,000자)

## 사용자 자료
- 없음

## 섹션

### s01 | Rust로 CLI를 만드는 이유와 프로젝트 시작
- 개념: 단일 바이너리·빠른 시작·메모리 안전성·생태계(clap 등) 같은 Rust CLI의 장점과 트레이드오프(컴파일 시간, 학습 곡선)를 말하고, `cargo new`로 logsift를 시작해 main.rs/lib.rs 분리 디렉터리 구조와 Cargo.toml 기본 항목을 잡습니다.
- 목표 분량: 3,200자
- 다루지 않을 것: clap 상세(s02), 릴리스 프로파일·최적화 설정(s10, s11), 의존성 감사(s12), 오류 타입 설계(s03).
- 필요한 자료: 없음

### s02 | 인자 파싱(clap)과 설정 파일
- 개념: clap derive API로 하위 명령·옵션·환경 변수 연동을 정의하고, serde+toml로 logsift.toml을 읽어 우선순위(기본값<파일<환경 변수<인자)대로 병합합니다. 설정 파일 위치는 directories 계열 크레이트로 플랫폼별 경로를 찾습니다.
- 목표 분량: 3,300자
- 다루지 않을 것: 오류 타입 정의와 종료 코드(s03), 셸 자동 완성 파일·man 페이지 배포(s10), 파일 읽기 로직(s04).
- 필요한 자료: 없음

### s03 | 오류 처리(thiserror, anyhow)와 종료 코드
- 개념: 라이브러리에는 thiserror로 LogsiftError 열거형, 바이너리에는 anyhow로 문맥(context) 추가, main에서 오류를 종료 코드로 바꾸는 패턴(std::process::ExitCode, 종료 코드 규약 예: 0 성공, 1 일치 없음/일반 오류, 2 사용법 오류). panic과 Result의 구분.
- 목표 분량: 3,200자
- 다루지 않을 것: 로깅으로 오류를 기록하는 법(s06), 오류 메시지 색상(s08), 테스트에서 종료 코드 검증(s07).
- 필요한 자료: 없음

### s04 | 파일과 표준 입출력 다루기
- 개념: 경로 인자가 없거나 `-`면 stdin을 읽는 관례, BufReader/BufWriter, stdout lock, 파이프가 닫힐 때(BrokenPipe) 조용히 끝내기, 비 UTF-8 경로와 내용(OsString, 바이트 처리), 원자적 파일 쓰기(임시 파일 후 rename), 디렉터리 순회(walkdir 또는 ignore).
- 목표 분량: 3,200자
- 다루지 않을 것: 병렬 파일 처리(s05), 진행 표시(s08), TTY 감지에 따른 색상(s08), 성능 측정(s11).
- 필요한 자료: 없음

### s05 | 비동기와 병렬 처리(tokio, rayon)
- 개념: CPU 바운드(여러 로그 파일 검색)는 rayon, I/O 바운드(원격 로그·업데이트 확인 같은 네트워크)는 tokio라는 선택 기준. rayon par_iter 예제, tokio 런타임을 main에서 필요할 때만 띄우는 법(#[tokio::main] vs 수동 Runtime), 둘을 섞을 때 spawn_blocking, Ctrl-C 처리(ctrlc 또는 tokio::signal).
- 목표 분량: 3,200자
- 다루지 않을 것: 벤치마크와 프로파일링(s11), 외부 프로세스 실행(s09), 진행 표시줄(s08).
- 필요한 자료: 없음

### s06 | 로깅과 진단
- 개념: 사용자 출력(stdout)과 진단(stderr)의 분리, log+env_logger와 tracing+tracing-subscriber 비교, -v/-q 횟수로 수준 조절(clap 연동), RUST_LOG 환경 변수, span으로 단계 시간 기록, RUST_BACKTRACE와 버그 리포트용 진단 정보(--version 상세 등).
- 목표 분량: 3,000자
- 다루지 않을 것: 오류 타입 설계(s03), 색상과 TUI(s08), 성능 프로파일링(s11).
- 필요한 자료: 없음

### s07 | 테스트(단위, 통합, 스냅샷)
- 개념: lib.rs로 로직을 분리해 단위 테스트(#[cfg(test)]), tests/ 디렉터리의 통합 테스트에서 assert_cmd+predicates로 바이너리 실행·종료 코드·출력 검증, tempfile(또는 assert_fs)로 임시 파일, insta로 스냅샷 테스트와 cargo insta review 흐름, 출력의 비결정적 요소(시간, 경로) 정규화.
- 목표 분량: 3,300자
- 다루지 않을 것: CI 파이프라인 설정(s13), 벤치마크(s11), 퍼징 같은 보안 테스트(s12).
- 필요한 자료: 없음

### s08 | 터미널 UI와 색상, 진행 표시
- 개념: TTY 여부 감지(std::io::IsTerminal), NO_COLOR 관례와 --color=auto|always|never, 색상 크레이트(anstream/owo-colors 등) 선택, indicatif 진행 표시줄과 stderr 출력, 표 출력, 더 복잡한 화면이 필요하면 ratatui 같은 TUI 프레임워크를 고려하는 기준, 대화형 프롬프트(dialoguer 등).
- 목표 분량: 3,000자
- 다루지 않을 것: 로깅 수준(s06), 병렬 처리 구조(s05), 성능(s11).
- 필요한 자료: 없음

### s09 | 외부 프로세스 호출과 서명된 업데이트
- 개념: std::process::Command로 외부 도구(예: git, 페이저 less) 호출, 셸을 거치지 않고 인자 배열로 넘기기, 종료 상태·출력 캡처, 타임아웃; 자기 업데이트(self-update) 구현 시 HTTPS 다운로드, 체크섬과 서명 검증(minisign/ed25519 등, 공개 키 내장), 원자적 바이너리 교체, 패키지 관리자로 설치된 경우 자기 업데이트를 끄는 판단.
- 목표 분량: 3,200자
- 다루지 않을 것: 릴리스 산출물 서명·배포 파이프라인 구성(s10, s13), 의존성 공급망 감사(s12).
- 필요한 자료: 없음

### s10 | 빌드와 크로스 컴파일과 배포
- 개념: release 프로파일 기본, rustup target과 타깃 트리플, cross 도구, musl 정적 링크, macOS/Windows 빌드는 CI 러너 활용, 셸 자동 완성·man 페이지 생성(clap_complete, clap_mangen)과 build.rs/xtask, 배포 채널(GitHub Releases, cargo install, cargo-binstall, Homebrew, 배포 자동화 도구 cargo-dist).
- 목표 분량: 3,200자
- 다루지 않을 것: 성능 위한 LTO/codegen-units 튜닝 상세(s11), 버전 정책과 변경 기록(s13), 업데이트 서명 검증 클라이언트 쪽(s09).
- 필요한 자료: 없음

### s11 | 성능 측정과 최적화
- 개념: 측정 먼저(hyperfine으로 명령 단위, criterion으로 함수 단위), 프로파일링(cargo flamegraph, perf), 흔한 병목(버퍼 없는 I/O, 불필요한 String 할당, 정규식 반복 컴파일, println! 잠금), 릴리스 프로파일 튜닝(lto, codegen-units, panic=abort, strip)과 바이너리 크기, 시작 시간.
- 목표 분량: 3,000자
- 다루지 않을 것: 병렬화 설계 자체(s05), 크로스 컴파일(s10), 의존성 수 감사 관점(s12).
- 필요한 자료: 없음

### s12 | 보안과 의존성 관리
- 개념: Cargo.lock 커밋, cargo audit(RustSec), cargo deny(라이선스·중복·출처), cargo-vet 개념, unsafe 최소화, 경로 순회·심볼릭 링크·임시 파일 경쟁 같은 CLI 특유 위험, 비밀 값 취급(로그에 남기지 않기, 환경 변수), 퍼징(cargo fuzz) 소개, 피처로 의존성 줄이기.
- 목표 분량: 3,100자
- 다루지 않을 것: 업데이트 서명 검증 구현(s09), CI 전체 구성(s13), 셸 인젝션 일반 설명(s09에서 다룸, 여기서는 한 줄 참조만).
- 필요한 자료: 없음

### s13 | 유지보수와 릴리스 운영
- 개념: SemVer를 CLI에 적용(인자·출력 형식·종료 코드가 공개 인터페이스), CHANGELOG(Keep a Changelog), 릴리스 자동화(cargo-release, release-plz), CI 구성(fmt, clippy, test, 여러 OS 매트릭스), MSRV 정책(rust-version 필드), 사용 중단(deprecation) 경고 절차, 이슈 템플릿과 진단 정보 수집, 핸드북 전체 마무리 체크리스트.
- 목표 분량: 3,100자
- 다루지 않을 것: 바이너리 빌드·배포 채널 상세(s10), 의존성 감사 도구 상세(s12), 테스트 작성법(s07).
- 필요한 자료: 없음
