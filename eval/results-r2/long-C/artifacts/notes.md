# 확인 필요 항목

## 1. Rust로 CLI를 만드는 이유와 프로젝트 시작

- Cargo.toml 예제의 `edition` 값: 현재 `cargo new`가 생성하는 기본 edition을 Cargo 공식 문서에서 확인
- Cargo.toml 예제의 `repository` URL은 자리 표시용 예시이므로 실제 저장소 주소로 바꿀지 확인

## 2. 인자 파싱(clap)과 설정 파일

- `toml`, `directories` 크레이트의 현재 메이저 버전을 crates.io에서 확인
- `Option<bool>` 필드를 clap derive가 값을 요구하는 옵션으로 처리하는지 clap 공식 문서(derive 레퍼런스)에서 확인

## 3. 오류 처리(thiserror, anyhow)와 종료 코드

- sysexits 값(EX_USAGE 64, EX_DATAERR 65, EX_NOINPUT 66, EX_SOFTWARE 70, EX_IOERR 74, EX_CONFIG 78)을 sysexits.h 원문에서 확인
- grep 종료 코드 0/1/2 관례를 GNU grep 매뉴얼에서 확인
- clap 인자 오류 시 종료 코드 2를 clap 문서(Error::exit)에서 확인
- panic 시 종료 코드 101을 Rust 표준 라이브러리 문서에서 확인
- main이 Err를 반환할 때 종료 코드 1인지 std::process::Termination 문서에서 확인

## 5. 비동기와 병렬 처리(tokio, rayon)

- `tokio` 피처 이름(`macros`, `rt`, `rt-multi-thread`, `signal`, `sync`)을 tokio 공식 문서에서 확인
- Cargo.toml 예제의 `rayon`, `tokio`, `futures`, `ctrlc` 메이저 버전을 crates.io에서 확인
- `#[tokio::main]`의 기본 런타임이 멀티스레드인지(`rt-multi-thread` 피처 필요 여부) tokio 문서에서 확인

## 6. 로깅과 진단

- tracing-subscriber fmt의 기본 출력 대상(stdout인지)을 tracing-subscriber 문서에서 확인
- log 기록을 tracing으로 넘기는 브리지(tracing-log, fmt의 기본 피처 포함 여부)를 tracing-subscriber/tracing-log 문서에서 확인
- EnvFilter 사용에 필요한 피처 이름 `env-filter`를 tracing-subscriber Cargo 피처 목록에서 확인
- clap derive의 `#[command(long_version = ...)]` 사용 가능 여부를 clap 문서에서 확인

## 7. 테스트(단위, 통합, 스냅샷)

- `[dev-dependencies]` 예제의 메이저 버전(assert_cmd 2, predicates 3, assert_fs 1, insta 1)이 현재 최신인지 crates.io에서 확인
- 예제의 "없는 경로" 종료 코드 2가 3장의 종료 코드 매핑과 일치하는지 3장 본문과 대조해 확인
- `Command::cargo_bin`이 현재 assert_cmd 버전에서 권장 API인지(지원 중단 여부) assert_cmd 문서에서 확인

## 8. 터미널 UI와 색상, 진행 표시

- NO_COLOR 규약 문구(값이 비어 있지 않으면 색을 끈다는 조건)를 no-color.org에서 확인
- owo-colors `OwoColorize`, indicatif `ProgressBar::hidden`/`suspend`/`println`/`finish_and_clear`, dialoguer `Confirm` API 이름을 각 크레이트 최신 문서에서 확인
- indicatif의 기본 출력 대상이 stderr인지 문서에서 확인
- Windows 터미널의 ANSI 색상 지원 처리 방식(본문에서 생략함, 필요 시 추가)을 확인

## 9. 외부 프로세스 호출과 서명된 업데이트

- `self_update`, `self-replace` 크레이트의 이름과 Windows 실행 파일 교체 동작을 crates.io와 각 문서에서 확인
- minisign/ed25519 서명 검증에 쓸 Rust 크레이트(예: `minisign-verify`, `ed25519-dalek`)와 API를 각 크레이트 문서에서 확인한 뒤 `verify_signature` 예제 구체화 여부 결정
- Windows에서 `Command`로 `.bat`/`.cmd` 실행 시 인자 이스케이프 규칙을 Rust 표준 라이브러리 문서에서 확인
- 시간 제한 크레이트(`wait-timeout` 등) 이름과 API를 crates.io에서 확인
- `NamedTempFile::persist`가 Windows에서 실행 중인 파일 대상 rename 시 실패하는지 `tempfile` 문서에서 확인

## 10. 빌드와 크로스 컴파일과 배포

- `actions/checkout`의 최신 메이저 버전을 GitHub Marketplace에서 확인
- `cargo-dist`가 자동화하는 범위(설치 스크립트, Homebrew 포뮬러 생성 등)와 현재 도구 이름을 공식 문서에서 확인
- `cross`(컨테이너 필요)와 `cargo-zigbuild`(glibc 버전 지정 가능 여부)의 동작 세부를 각 저장소 README에서 확인
- `cargo binstall`이 GitHub Releases 아카이브를 찾는 이름 규칙을 cargo-binstall 문서에서 확인
- `clap_mangen::Man::render`, `clap_complete::generate` 시그니처를 docs.rs에서 확인

## 11. 성능 측정과 최적화

- `cargo bloat`(cargo-bloat) 도구 이름과 사용법을 crates.io 또는 저장소 README에서 확인
- `std::sync::LazyLock`이 안정화된 Rust 버전과 프로젝트 MSRV가 맞는지 Rust 릴리스 노트에서 확인
- `criterion`에서 `std::hint::black_box` 사용 권장 여부와 최신 메이저 버전을 criterion 문서에서 확인

## 12. 보안과 의존성 관리

- cargo-deny `deny.toml`의 `[licenses] allow`, `[bans] multiple-versions`/`deny`, `[sources] unknown-registry` 키 이름이 최신 cargo-deny 문서와 맞는지 확인
- `cargo-vet`의 신뢰 공유(다른 조직 검토 가져오기) 동작 설명이 공식 문서와 맞는지 확인
- 의존성 unsafe 사용 점검 도구(`cargo-geiger` 등)를 언급할지 공식 저장소에서 유지 상태 확인
- `cargo-fuzz`가 여전히 nightly 툴체인을 요구하는지 cargo-fuzz 문서에서 확인

## 13. 유지보수와 릴리스 운영

- release-plz와 cargo-release가 각각 수행하는 작업 범위(릴리스 PR 생성, 게시, 태그 등)를 각 도구 공식 문서에서 확인
- 0.x 단계에서 마이너 번호를 깨는 변경에 쓰는 관례가 Cargo semver 해석과 일치하는지 Cargo 문서에서 확인

