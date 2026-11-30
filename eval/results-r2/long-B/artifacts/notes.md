# 확인 필요 항목

## 1장. Rust로 CLI를 만드는 이유와 프로젝트 시작

- `Cargo.toml` 예제의 `edition = "2021"`이 집필 시점 최신 edition인지(2024 edition 안정화 여부) Rust 공식 edition 가이드에서 확인
- `regex` 크레이트의 현재 메이저 버전을 crates.io에서 확인

## 3장. 오류 처리(thiserror, anyhow)와 종료 코드

- clap 사용법 오류의 기본 종료 코드 값을 clap 공식 문서(Error::exit)에서 확인
- sysexits 관례(EX_USAGE, EX_DATAERR, EX_NOINPUT, EX_IOERR, EX_CONFIG)의 구체 숫자를 sysexits.h에서 확인
- Rust panic 시 종료 코드 값(플랫폼별)을 Rust 표준 라이브러리 문서에서 확인
- stdin/stdout/stderr 병기가 1~2장에서 이미 나왔는지 확인(3장에서 "표준 오류(stderr)"로 병기함)

## 5장. 비동기와 병렬 처리(tokio, rayon)

- Ctrl-C(SIGINT) 중단 시 관례적 종료 코드 값(128+시그널 번호, Windows 관례 포함)을 플랫폼 문서에서 확인
- rayon, tokio, futures 크레이트의 현재 메이저 버전을 crates.io에서 확인

## 7장. 테스트(단위, 통합, 스냅샷)

- assert_cmd 최신 버전에서 `Command::cargo_bin`이 폐기 예정이고 `cargo_bin!` 매크로가 권장되는지 assert_cmd 문서에서 확인
- insta의 `filters`, `json` 기능 플래그 이름과 필요 여부를 insta 문서에서 확인
- predicates의 정규식 조건 함수 이름(`predicate::str::is_match`)을 predicates 문서에서 확인
- `tests/common/mod.rs`를 cargo가 별도 테스트 대상으로 잡지 않는다는 동작을 Cargo 문서(테스트 대상 자동 탐색)에서 확인

## 8장. 터미널 UI와 색상, 진행 표시

- `NO_COLOR` 관례의 정확한 규정 문구(값이 비어 있지 않을 때만 적용되는지)를 no-color.org에서 확인
- anstream이 Windows 콘솔 ANSI 지원을 처리하는 조건과 `NO_COLOR` 자동 반영 여부를 anstream 문서에서 확인
- indicatif, owo-colors 최신 메이저 버전을 crates.io에서 확인
- indicatif `ProgressDrawTarget::hidden`, `ProgressBar::println`/`suspend` API 이름과 기본 그리기 대상이 stderr인지 docs.rs에서 확인

## 9장. 외부 프로세스 호출과 서명된 업데이트

- wait-timeout 크레이트의 이름과 API(`wait_timeout`)를 crates.io/docs.rs에서 확인
- 서명 검증 예제의 `PublicKey::from_bytes`/`verify` API는 의사 코드이며, 실제로 쓸 크레이트(minisign-verify, ed25519-dalek 등)의 API를 docs.rs에서 확인
- self-replace, self_update 크레이트의 존재와 Windows 교체 지원 범위를 crates.io에서 확인
- which 크레이트의 `which::which` 함수 시그니처를 docs.rs에서 확인

## 10장. 빌드와 크로스 컴파일과 배포

- cargo-deb(및 rpm용 도구) 크레이트 이름과 현재 유지 상태를 crates.io에서 확인
- cargo-dist의 구체 기능 범위(설치 스크립트, Homebrew formula 생성 등)와 현재 이름을 공식 문서에서 확인
- clap_mangen `Man::new(...).render(...)`와 clap_complete `generate` 시그니처를 docs.rs 최신 버전에서 확인
- cross 도구가 `aarch64-unknown-linux-musl` 타깃 이미지를 기본 제공하는지 cross 저장소에서 확인

## 11장. 성능 측정과 최적화

- criterion 현재 버전(0.x 계열)과 `dev-dependencies` 표기를 crates.io에서 확인
- 최신 criterion에서 `criterion::black_box`가 폐기되고 `std::hint::black_box` 사용을 권하는지 criterion 문서에서 확인
- `cargo install flamegraph`와 `cargo flamegraph --bin` 사용법을 flamegraph 저장소 README에서 확인
- `std::sync::LazyLock` 안정화 시점과 MSRV 영향을 Rust 릴리스 노트에서 확인

## 13장. 유지보수와 릴리스 운영

- `rust-version` 예제와 CI 매트릭스의 MSRV 값 "1.xx"를 실제 Rust 버전으로 교체할지 확인
- `actions/checkout@v4`, `dtolnay/rust-toolchain@master` 액션 버전·참조 방식을 GitHub Actions 문서에서 확인
- release-plz와 cargo-release의 기능 범위(PR 생성, 태그, crates.io 게시) 설명이 현재 공식 문서와 맞는지 확인
- 0.x 단계에서 마이너 올림을 호환 파괴로 보는 Cargo의 SemVer 관례를 Cargo Book에서 확인

