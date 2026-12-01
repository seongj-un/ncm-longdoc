# 확인 필요 항목

## 2. 인자 파싱(clap)과 설정 파일

- `toml`, `directories` 크레이트의 현재 버전을 crates.io에서 확인해야 합니다.
- clap `ValueEnum` 열거형에 serde `Deserialize`를 함께 derive하는 예제가 그대로 컴파일되는지 확인해야 합니다.

## 4. 파일과 표준 입출력 다루기

- `std::io::IsTerminal`이 안정화된 Rust 버전을 Rust 릴리스 노트에서 확인(본문에는 버전 미기재)
- tempfile 크레이트 `NamedTempFile::persist`의 오류 타입(`PersistError`의 `error` 필드) 형태를 docs.rs에서 확인

## 7. 테스트(단위, 통합, 스냅샷)

- assert_cmd, predicates, insta의 현재 메이저 버전을 crates.io에서 확인해야 합니다.
- assert_cmd 최신 버전에서 `Command::cargo_bin`이 지원 중단(cargo_bin! 매크로 권장)되었는지 assert_cmd 문서에서 확인해야 합니다.
- assert_cmd 출력을 스냅샷으로 남기는 도우미 크레이트(insta-cmd 등)의 이름과 상태를 crates.io에서 확인해야 합니다.

## 8. 터미널 UI와 색상, 진행 표시

- CLICOLOR_FORCE 등 NO_COLOR 외 색상 관례 변수의 정확한 의미와 우선순위를 확인해야 합니다(no-color.org, bixense.com/clicolors).
- `std::io::IsTerminal`이 안정화된 Rust 버전을 확인해야 합니다(Rust 릴리스 노트).
- indicatif의 `ProgressDrawTarget::stderr()`가 비터미널에서 자동으로 숨는지, `with_template`/`finish_and_clear`/`suspend` API 이름을 indicatif 문서에서 확인해야 합니다.

## 9. 외부 프로세스 호출과 서명된 업데이트

- ed25519-dalek의 `VerifyingKey::from_bytes`, `verify_strict`, `Signature::from_bytes` API가 사용하려는 메이저 버전과 맞는지 crate 문서(docs.rs)에서 확인
- `which` 크레이트의 `which::which` 함수 이름과 Windows 확장자(PATHEXT) 처리 범위를 crate 문서에서 확인
- 타임아웃용 크레이트(wait-timeout 등)의 이름과 API를 crates.io에서 확인
- self_update, minisign-verify 등 자체 업데이트·서명 검증 크레이트의 기능 범위를 crate 문서에서 확인

## 11. 성능 측정과 최적화

- criterion 크레이트의 현재 버전과 `black_box`를 criterion에서 가져오는지(`std::hint::black_box` 권장 여부)를 crates.io와 criterion 문서에서 확인

