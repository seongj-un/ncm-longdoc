# Rust로 만드는 CLI 도구 개발 실무 핸드북

## 1. Rust로 CLI를 만드는 이유와 프로젝트 시작

Go, Python, Node.js로도 CLI는 충분히 만들 수 있습니다. 그런데도 Rust를 고른다면 얻는 것과 치르는 것을 먼저 따져 봐야 합니다.

### 얻는 것과 치르는 것

Rust로 만든 도구는 단일 바이너리로 배포합니다. 사용자는 런타임이나 인터프리터를 따로 설치하지 않습니다. 가상 머신이나 인터프리터를 띄우는 비용이 없어서 시작도 빠릅니다. 메모리 안전성은 컴파일러가 보장합니다. 오류 처리도 타입으로 강제합니다. 실패할 수 있는 함수는 `Result`를 돌려주고, 호출하는 쪽은 `?`로 넘기든 직접 처리하든 무언가를 해야 합니다. 오류를 모르고 지나칠 수 없습니다.

비용도 분명합니다. 컴파일 시간이 깁니다. 특히 의존성이 많으면 첫 빌드가 오래 걸립니다. 소유권, 빌림, 트레잇을 익히는 학습 곡선도 있습니다. 그래서 빠르게 이것저것 시험해 보는 프로토타이핑에는 불리합니다.

판단 기준은 다음과 같습니다. 하루에도 여러 번 실행하는 도구, 여러 플랫폼에 배포할 도구, 오래 유지할 도구라면 Rust가 잘 맞습니다. 한 번 쓰고 버릴 스크립트나 팀이 이미 익숙한 언어로 금방 끝낼 작업이라면 다른 언어가 낫습니다.

### `ferret` 프로젝트 만들기

이 문서는 `ferret`이라는 도구를 장마다 조금씩 키웁니다. `ferret`은 파일을 찾아 텍스트 패턴을 검색하고 결과를 요약하는 CLI입니다. 크레이트 이름과 바이너리 이름은 모두 `ferret`입니다.

```sh
cargo new ferret
cd ferret
```

`cargo new`는 `Cargo.toml`과 `src/main.rs`를 만들고 Git 저장소도 초기화합니다. 여기에 파일을 더해 다음 구조로 나눕니다.

```text
ferret/
├── Cargo.toml
├── src/
│   ├── main.rs   # 얇은 진입점
│   ├── lib.rs    # 핵심 로직
│   └── cli.rs    # 인자 정의
├── tests/        # 통합 테스트
└── benches/      # 벤치마크
```

`main.rs`는 인자 파싱을 호출하고, 라이브러리를 실행하고, 종료 코드를 돌려주는 일만 합니다. 실제 로직은 `lib.rs`에 둡니다. 이렇게 하면 테스트에서 라이브러리 함수를 바로 부를 수 있고, 나중에 다른 프로그램에서도 재사용하기 쉽습니다. `cli.rs`의 인자 정의는 2장, `tests/`는 7장, `benches/`는 11장에서 채웁니다.

```rust
// src/main.rs
use std::process::ExitCode;

fn main() -> ExitCode {
    // 라이브러리 함수 호출
    match ferret::run() {
        Ok(()) => ExitCode::SUCCESS,
        Err(_) => ExitCode::FAILURE,
    }
}
```

```rust
// src/lib.rs
pub fn run() -> Result<(), Box<dyn std::error::Error>> {
    Ok(())
}
```

`main.rs`는 `ferret::` 경로로 같은 패키지의 라이브러리를 가져다 씁니다. 오류 타입 설계와 종료 코드 매핑은 3장에서 다듬습니다.

### Cargo.toml 기본

```toml
[package]
name = "ferret"
version = "0.1.0"
edition = "2021"  # cargo new가 만든 값 유지
description = "파일에서 텍스트 패턴을 찾아 요약하는 CLI"
license = "MIT OR Apache-2.0"
repository = "https://github.com/example/ferret"

[dependencies]
# 의존성은 장마다 추가, 버전은 최신 버전 확인
```

`[lib]`과 `[[bin]]`은 따로 적지 않아도 됩니다. Cargo는 `src/lib.rs`를 라이브러리로, `src/main.rs`를 패키지 이름과 같은 바이너리로 자동 인식합니다.

### 워크스페이스는 언제 필요한가

처음부터 워크스페이스(workspace)로 시작할 필요는 없습니다. 바이너리가 여럿으로 늘어날 때, 핵심 라이브러리를 별도 크레이트로 공개할 때, 빌드 시간을 줄이려고 크레이트를 나눌 때 옮기면 됩니다. bin과 lib를 이미 나눠 두었다면 옮기는 작업도 어렵지 않습니다.

### 흔한 실수

- 모든 로직을 `main.rs`에 몰아넣음: 테스트에서 함수를 부를 수 없습니다. 로직을 `lib.rs`로 옮기고 `main.rs`는 호출만 하게 합니다.
- 필요 없는 워크스페이스: 크레이트 사이를 오가느라 관리 부담만 늘어납니다. 위 기준에 해당할 때 나눕니다.
- 바이너리 크레이트의 `Cargo.lock`을 커밋하지 않음: 빌드할 때마다 의존성 버전이 달라져 재현이 안 됩니다. 바이너리라면 커밋합니다. 보안 측면은 12장에서 다룹니다.
- 디버그 빌드로 속도 판단: 디버그 빌드는 최적화를 하지 않아 느립니다. 속도를 볼 때는 `cargo build --release`로 빌드합니다. 빌드 설정은 10장에서 다룹니다.

다음 장에서는 `cli.rs`를 채워 `ferret`이 명령줄 인자와 설정 파일을 읽게 만듭니다.

## 2. 인자 파싱(clap)과 설정 파일

1장에서 만든 `ferret`의 `src/cli.rs`에 명령줄 인터페이스를 채웁니다. 목표는 인자, 설정 파일, 환경 변수를 합쳐 실행 설정 하나를 만드는 것입니다.

### derive와 builder

`clap`은 두 가지 API를 제공합니다. builder API는 코드로 인자를 하나씩 조립합니다. derive API는 구조체에 속성을 붙여 선언합니다. 인자 정의가 곧 타입이므로 파싱 결과를 검증된 값으로 받습니다. 대부분의 CLI는 derive로 충분합니다. 플러그인처럼 런타임에 인자 구조가 바뀔 때만 builder를 고려합니다.

```toml
[dependencies]
# env 피처가 없으면 #[arg(env = ...)]가 동작하지 않음
clap = { version = "4", features = ["derive", "env"] }
serde = { version = "1", features = ["derive"] }
# toml, directories: 최신 버전 확인 후 추가
```

### 인자 정의

서브커맨드는 열거형으로, 공통 옵션은 최상위 구조체에 `global = true`로 둡니다. 여러 서브커맨드가 같은 옵션 묶음을 쓰면 `#[command(flatten)]`으로 공유합니다. 플래그는 `bool`, 반복 플래그는 `ArgAction::Count`, 값 옵션은 `Option<T>`나 `Vec<T>`, 위치 인자는 `PathBuf`로 받습니다.

```rust
use clap::{ArgAction, Args, Parser, Subcommand, ValueEnum};
use std::path::PathBuf;

#[derive(Parser)]
#[command(name = "ferret", version, about)]
pub struct Cli {
    /// 설정 파일 경로
    #[arg(long, global = true, env = "FERRET_CONFIG")]
    pub config: Option<PathBuf>,
    /// 반복하면 출력이 자세해짐(-vv)
    #[arg(short, action = ArgAction::Count, global = true)]
    pub verbose: u8,
    #[arg(long, value_enum, global = true)]
    pub color: Option<ColorChoice>,
    #[command(subcommand)]
    pub command: Command,
}

#[derive(Clone, ValueEnum)]
pub enum ColorChoice { Auto, Always, Never }

#[derive(Subcommand)]
pub enum Command {
    Search(SearchArgs),
    Summary { path: PathBuf },
}

#[derive(Args)]
pub struct SearchArgs {
    pub pattern: String,
    pub paths: Vec<PathBuf>,
    /// 최대 탐색 깊이
    #[arg(long, env = "FERRET_MAX_DEPTH")]
    pub max_depth: Option<usize>,
}
```

환경 변수 이름은 `FERRET_` 접두사로 통일합니다. `-v`를 로그 수준으로 바꾸는 일은 6장, `--color`의 실제 처리는 8장에서 다룹니다.

### 설정 파일과 위치

설정 파일은 serde `Deserialize`와 `toml::from_str`로 읽습니다. `#[serde(default)]`는 빠진 키를 허용하고, `deny_unknown_fields`는 오타 난 키를 오류로 만듭니다. 경로는 `directories::ProjectDirs`로 얻습니다. 이 크레이트가 Linux의 XDG 규칙, macOS, Windows의 경로 차이를 대신 처리합니다. `--config`와 `FERRET_CONFIG`가 있으면 그 경로가 우선합니다.

```rust
use directories::ProjectDirs;
use serde::Deserialize;
use std::{fs, io, path::Path};

#[derive(Deserialize, Default)]
#[serde(default, deny_unknown_fields)]
pub struct FileConfig {
    pub max_depth: Option<usize>,
}

pub fn load_file(cli_path: Option<&Path>) -> anyhow::Result<FileConfig> {
    let path = match cli_path {
        Some(p) => p.to_path_buf(),
        None => match ProjectDirs::from("", "", "ferret") {
            Some(d) => d.config_dir().join("config.toml"),
            None => return Ok(FileConfig::default()),
        },
    };
    match fs::read_to_string(&path) {
        Ok(s) => Ok(toml::from_str(&s)?),
        // 파일이 없으면 정상, 기본값 사용
        Err(e) if e.kind() == io::ErrorKind::NotFound => Ok(FileConfig::default()),
        Err(e) => Err(e.into()),
    }
}
```

파일이 없는 것은 정상이고, 파싱 실패는 오류입니다. 그 오류를 사용자에게 어떻게 보여 줄지는 3장에서 다룹니다.

### 우선순위 병합

순서는 기본값 < 설정 파일 < 환경 변수 < 명령줄 인자입니다. `clap`이 환경 변수와 인자를 한 필드에 합치므로 병합은 두 단계로 끝납니다. 이때 병합 대상 필드에 `default_value`를 쓰면 안 됩니다. 사용자가 지정한 값과 기본값을 구분하지 못해 설정 파일 값을 덮어씁니다. 필드는 `Option`으로 받고 기본값은 마지막에 채웁니다.

```rust
pub struct Config { pub max_depth: usize }

pub fn merge(args: &SearchArgs, file: FileConfig) -> Config {
    Config {
        max_depth: args.max_depth.or(file.max_depth).unwrap_or(32),
    }
}
```

`src/lib.rs`에는 `clap` 타입이 아니라 `Config`만 넘깁니다. 라이브러리가 인자 형식에 묶이지 않습니다.

### 흔한 실수

- `env` 피처 누락: 환경 변수를 설정해도 무시됩니다. `clap` 피처에 `env`를 추가합니다.
- `default_value`가 설정 파일을 가림: 설정 파일 값이 적용되지 않습니다. `Option`으로 받고 병합 뒤 기본값을 채웁니다.
- `Option<bool>` 플래그 오용: 값을 요구하는 옵션이 되어 `--flag true`처럼 써야 합니다. 켜고 끄는 플래그는 `bool`로 받습니다.
- 설정 경로 하드코딩: `~/.config` 문자열은 Windows와 macOS에서 맞지 않습니다. `ProjectDirs`를 씁니다.
- 알 수 없는 키를 조용히 무시: 오타가 반영되지 않아도 알아채지 못합니다. `deny_unknown_fields`를 붙입니다.

## 3. 오류 처리(thiserror, anyhow)와 종료 코드

2장에서 만든 설정 읽기는 파일이 깨져 있으면 실패합니다. 그 실패를 누가 읽고 무엇을 하는지에 따라 오류 처리 방식이 달라집니다. 호출자가 오류 종류를 보고 분기해야 하면 구체 타입이 필요합니다. 사용자에게 보여 주고 끝나면 메시지 사슬만 있으면 됩니다. `ferret`은 이 기준으로 `src/lib.rs`에는 `thiserror`를, 바이너리 쪽에는 `anyhow`를 씁니다.

### 라이브러리 계층: thiserror

`#[derive(Error)]`로 열거형을 만들고 `#[error("...")]`로 메시지를 붙입니다. `#[from]`은 `?`로 하위 오류를 자동 변환하고, `#[source]`는 원인을 보존합니다. 원인 메시지를 상위 `#[error]` 문자열에 다시 넣으면 사슬을 출력할 때 같은 문장이 두 번 나옵니다.

```rust
// src/lib.rs
#[derive(Debug, thiserror::Error)]
pub enum FerretError {
    #[error("패턴을 컴파일할 수 없습니다: {pattern}")]
    Pattern { pattern: String, #[source] source: regex::Error },
    #[error("설정 파일 형식이 잘못되었습니다")]
    Config(#[from] toml::de::Error),
    #[error("입력 경로가 없습니다: {0}")]
    NoInput(std::path::PathBuf),
}
```

### 애플리케이션 계층: anyhow

바이너리는 `anyhow::Result<T>`를 반환하고 `.context()`로 "무엇을 하다가 실패했는지"를 쌓습니다. 메시지에 경로 같은 구체 값을 넣으려면 `.with_context(|| ...)`를 씁니다. 클로저라서 실패할 때만 문자열을 만듭니다. 즉석 오류는 `bail!`이나 `anyhow!`로 만듭니다. 출력은 `{:#}`이면 사슬이 한 줄로, `{:?}`이면 `Caused by` 목록으로 나옵니다.

### main에서 종료 코드로

`main`이 `Result`를 직접 반환하면 오류가 Debug 형식으로 찍히고 종료 코드는 1로 고정됩니다. 그래서 `fn main() -> ExitCode`에서 `run()`의 결과를 받아 직접 출력하고 매핑합니다. `std::process::exit`는 소멸자를 실행하지 않아 버퍼에 남은 출력이 사라질 수 있습니다. `main`에서 `ExitCode`를 반환하는 편이 안전합니다.

```rust
// src/main.rs
use std::process::ExitCode;
use anyhow::Context;

fn run() -> anyhow::Result<()> {
    let path = std::path::Path::new("ferret.toml");
    let text = std::fs::read_to_string(path)
        .with_context(|| format!("설정 파일 {} 읽기 실패", path.display()))?;
    let _cfg = ferret::parse_config(&text).context("설정 해석 실패")?;
    Ok(())
}

fn main() -> ExitCode {
    match run() {
        Ok(()) => ExitCode::SUCCESS,
        Err(e) => {
            // 표준 오류로 사슬을 한 줄 출력
            eprintln!("ferret: {e:#}");
            match e.downcast_ref::<ferret::FerretError>() {
                Some(ferret::FerretError::Config(_)) => ExitCode::from(78), // EX_CONFIG
                Some(ferret::FerretError::NoInput(_)) => ExitCode::from(66), // EX_NOINPUT
                _ => ExitCode::FAILURE,
            }
        }
    }
}
```

종료 코드 체계는 두 갈래입니다. 하나는 0 성공, 1 실패만 쓰는 단순한 방식입니다. 다른 하나는 sysexits 관례(`EX_USAGE` 64, `EX_DATAERR` 65, `EX_NOINPUT` 66, `EX_SOFTWARE` 70, `EX_IOERR` 74, `EX_CONFIG` 78)입니다. sysexits는 모든 도구가 따르는 표준이 아닙니다. grep처럼 0 일치, 1 일치 없음, 2 오류로 나누는 설계도 있습니다. `ferret`도 검색 결과 없음을 따로 알릴지 정해야 합니다. clap은 인자 오류 때 스스로 2로 종료하므로 우리 매핑과 겹치지 않게 맞춥니다. 스크립트가 종료 코드에 의존하므로 한 번 정하면 바꾸기 어렵습니다.

### panic과 unwrap의 자리

panic과 `unwrap`/`expect`는 프로그램 버그, 곧 불변식 위반에만 씁니다. 테스트와 프로토타입도 예외입니다. `expect`에는 왜 실패할 수 없는지를 적습니다. 사용자 입력이나 환경 때문에 생기는 실패는 반드시 `Result`로 돌려줍니다. panic은 종료 코드 101과 백트레이스 안내(`RUST_BACKTRACE`)를 내므로 사용자에게 친절하지 않습니다.

### 흔한 실수

- 라이브러리 공개 API가 `anyhow::Error`를 반환함. 호출자가 분기할 수 없습니다. `thiserror` 열거형으로 바꿉니다.
- 컨텍스트 없는 `?`. "No such file or directory"만 나와 어떤 파일인지 모릅니다. `with_context`로 경로를 넣습니다.
- `#[error]`에 원인 메시지를 중복함. 사슬에 같은 문장이 반복됩니다. `#[source]`에 맡깁니다.
- `main`에서 `process::exit` 호출. 출력 끝부분이 사라집니다. `ExitCode`를 반환합니다.
- 사용자 입력 처리에 `unwrap` 사용. 잘못된 입력에 panic이 납니다. `Result`로 돌려줍니다.

`| head`로 출력이 끊길 때의 처리는 4장에서, 오류를 로그로 남기는 방법은 6장에서 다룹니다.

## 4. 파일과 표준 입출력 다루기

`ferret`은 파일과 표준 입력(stdin)에서 읽고 결과를 표준 출력(stdout)으로, 진단은 표준 오류(stderr)로 보냅니다. 이 장은 그 흐름을 바르고 빠르게 만드는 표준 라이브러리 기본기를 다룹니다.

### 버퍼링과 stdout 잠금

`println!`은 호출마다 stdout을 잠그고, 줄 단위로 내보냅니다. 출력이 많으면 이 비용이 쌓입니다. stdout을 한 번 `lock()`하고 `BufWriter`로 감싼 뒤 `writeln!`으로 씁니다. `BufWriter`는 드롭될 때도 flush하지만 그때 난 오류는 무시되므로 끝에서 `flush()`를 직접 호출합니다.

```rust
use std::io::{self, BufWriter, Write};

let mut out = BufWriter::new(io::stdout().lock());
for m in &matches {
    writeln!(out, "{}:{}: {}", m.path.display(), m.line, m.text)?;
}
out.flush()?; // 오류를 놓치지 않도록 직접 호출
```

읽기는 `BufReader`의 `lines()`가 간단하고, 줄마다 할당을 피하려면 `read_line`으로 버퍼 하나를 재사용합니다.

### `-`와 stdin 통합

경로 자리에 `-`가 오면 stdin으로 읽는 것이 관례입니다. 경로 인자가 아예 없을 때 stdin을 읽을지도 정해야 합니다. `ferret`은 stdin이 파이프일 때만 읽습니다. 파일과 stdin을 `Box<dyn BufRead>`로 묶으면 이후 코드는 입력 종류를 모릅니다.

```rust
use std::io::{self, BufRead, BufReader, IsTerminal};
use std::{fs::File, path::Path};
use anyhow::{bail, Context, Result};

pub fn open_input(path: &Path) -> Result<Box<dyn BufRead>> {
    if path.as_os_str() == "-" {
        let stdin = io::stdin();
        // 터미널에서 입력을 기다리며 멈추는 상황 방지
        if stdin.is_terminal() {
            bail!("입력이 없습니다. 파일 경로나 파이프를 주십시오");
        }
        return Ok(Box::new(stdin.lock()));
    }
    let f = File::open(path)
        .with_context(|| format!("{} 열기 실패", path.display()))?;
    Ok(Box::new(BufReader::new(f)))
}
```

`std::io::IsTerminal` 트레잇으로 stdin이나 stdout이 터미널인지 판단합니다. 이 판단을 색상과 진행 표시에 쓰는 방법은 8장에서 다룹니다.

### 경로는 `Path`로

Unix 파일명은 UTF-8이 아닌 바이트일 수 있습니다. 그래서 경로는 `String` 대신 `Path`/`PathBuf`/`OsStr`로 다룹니다. `to_str().unwrap()`은 이런 파일명에서 panic합니다. `to_string_lossy()`는 화면 표시에만 씁니다. 파일 내용도 UTF-8이 아닐 수 있으므로 검색 도구라면 바이트로 읽는 선택지를 고려합니다.

### 디렉터리 순회

`walkdir`는 단순 재귀 순회에 깊이 제한과 심볼릭 링크 추적 옵션을 줍니다. `ignore`는 `.gitignore`와 숨김 파일 규칙을 존중합니다. 사용자가 저장소 안에서 검색하는 `ferret`에는 `ignore`가 맞습니다. 병렬 순회는 5장에서 다룹니다.

### 원자적 쓰기

결과 파일을 바로 덮어쓰면 중간에 실패할 때 반쯤 쓴 파일이 남습니다. 같은 디렉터리에 임시 파일을 만들어 쓰고 flush(필요하면 `sync_all`)한 뒤 `rename`합니다. `tempfile`의 `NamedTempFile::new_in(dir)`과 `persist`가 이 과정을 줄여 줍니다. 다른 파일 시스템 사이 rename은 실패하므로 임시 파일 위치가 중요합니다.

### BrokenPipe

Rust 프로그램은 SIGPIPE를 무시하므로 `ferret ... | head`에서 읽는 쪽이 닫히면 쓰기가 `ErrorKind::BrokenPipe` 오류로 돌아옵니다. `println!`은 이때 panic합니다. 3장의 `main`에서 오류 사슬을 훑어 이 종류면 조용히 성공으로 끝냅니다.

```rust
let broken = err.chain().any(|e| matches!(
    e.downcast_ref::<io::Error>(),
    Some(io) if io.kind() == io::ErrorKind::BrokenPipe));
if broken { return ExitCode::SUCCESS; }
```

### 흔한 실수

- 출력이 느림: 줄마다 `println!`을 호출합니다. 잠근 stdout을 `BufWriter`로 감싸 `writeln!`으로 씁니다.
- 특정 파일명에서 panic: `to_str().unwrap()`이 원인입니다. `Path`를 그대로 넘기고 표시할 때만 `display()`를 씁니다.
- `| head`에서 panic 메시지: BrokenPipe를 검사해 정상 종료합니다.
- 출력 끝부분 유실: `flush()`를 빠뜨렸습니다. 반환 전에 호출하고 오류를 전파합니다.
- rename 실패: 임시 파일을 `/tmp`에 만들었습니다. 대상과 같은 디렉터리에 만듭니다.

## 5. 비동기와 병렬 처리(tokio, rayon)

4장에서 얻은 파일 목록을 하나씩 검색하면 `ferret`은 큰 저장소에서 느려집니다. 느린 원인은 둘로 나뉩니다. 응답을 "기다리는 작업"과 CPU로 "계산하는 작업"입니다. 원인에 따라 고를 도구가 다릅니다.

### 고르는 기준

- 네트워크 요청처럼 대기가 많은 I/O 바운드 작업: `tokio` 같은 비동기 런타임
- 많은 파일의 내용을 검색하는 CPU 바운드 작업: `rayon`의 데이터 병렬
- 둘 다 아니면: 동기 코드로 충분합니다

비동기에는 비용이 있습니다. 의존성과 컴파일 시간이 늘어납니다. 한 함수를 `async`로 바꾸면 호출하는 쪽도 `async`가 되어야 하는 전파 문제도 생깁니다. 로컬 파일만 검색하는 `ferret`의 핵심 기능에는 `rayon`이 맞습니다.

```toml
[dependencies]
rayon = "1"   # 최신 버전 확인
# 네트워크 기능을 넣을 때만 추가
tokio = { version = "1", features = ["macros", "rt", "signal", "sync"] }  # 최신 버전과 피처 이름 확인
futures = "0.3"  # 최신 버전 확인
ctrlc = "3"      # 최신 버전 확인
```

`tokio`는 기능을 피처로 나눕니다. 쓰는 기능의 피처만 켜야 컴파일 시간이 덜 늘어납니다.

### rayon으로 파일 검색 병렬화

`iter()`를 `par_iter()`로 바꾸면 작업이 스레드 풀에 나뉩니다. 병렬 작업 안에서는 stdout에 직접 쓰지 않습니다. 결과를 모은 뒤 한 번에 출력해야 줄이 섞이지 않습니다.

```rust
use rayon::prelude::*;

pub fn search_all(files: &[PathBuf], pat: &Regex, jobs: usize) -> anyhow::Result<Vec<Hit>> {
    // --jobs 값으로 스레드 수 지정
    let pool = rayon::ThreadPoolBuilder::new().num_threads(jobs).build()?;
    let mut hits: Vec<Hit> = pool.install(|| {
        files.par_iter()
            .filter_map(|p| search_file(p, pat).ok())
            .flatten()
            .collect()
    });
    hits.sort_by(|a, b| a.path.cmp(&b.path)); // 출력 순서 고정
    Ok(hits)
}
```

`collect`는 입력 순서를 보존하지만, 결과를 채널이나 `Mutex`로 모으면 순서가 바뀝니다. 그때는 위처럼 정렬합니다. 일치 개수만 세면 `AtomicUsize` 하나로 충분합니다. `--jobs` 옵션 정의는 2장 방식을 따릅니다.

### tokio 런타임과 동시성 제한

원격 저장소에서 파일을 받아 오는 기능처럼 네트워크 대기가 길면 `tokio`를 씁니다. `#[tokio::main]`은 기본으로 멀티스레드 런타임을 만듭니다. 짧게 실행되고 요청 몇 개만 보내는 CLI라면 `flavor = "current_thread"`가 가볍고 충분합니다.

요청마다 무제한으로 `spawn`하면 파일 핸들이나 연결이 바닥나고 서버가 요청을 거절합니다. `futures`의 `buffer_unordered`로 상한을 둡니다.

```rust
#[tokio::main(flavor = "current_thread")]
async fn main() -> anyhow::Result<()> {
    let bodies: Vec<_> = futures::stream::iter(urls)
        .map(|u| fetch(u))
        .buffer_unordered(8) // 동시 요청 상한
        .collect()
        .await;
    Ok(())
}
```

태스크를 따로 `spawn`하는 구조라면 `tokio::sync::Semaphore`의 허가를 받은 태스크만 실행하게 합니다.

### 섞어 쓰기: spawn_blocking

비동기 태스크 안에서 무거운 검색이나 블로킹 파일 I/O를 직접 실행하면 런타임 스레드가 멈춥니다. 그동안 다른 태스크도 진행하지 못합니다. 이런 작업은 `tokio::task::spawn_blocking`으로 넘기고, 그 안에서 `rayon`을 호출합니다.

```rust
let hits = tokio::task::spawn_blocking(move || search_all(&files, &pat, jobs)).await??;
```

### Ctrl-C 처리

비동기 코드에서는 `tokio::signal::ctrl_c()`를 `tokio::select!`로 작업과 경주시켜 취소합니다. 동기 코드에서는 `ctrlc` 크레이트로 `AtomicBool` 플래그를 세우고, 작업 루프가 그 값을 확인해 멈춥니다.

```rust
let stop = Arc::new(AtomicBool::new(false));
let s = stop.clone();
ctrlc::set_handler(move || s.store(true, Ordering::SeqCst))?;
// par_iter 안에서 stop을 확인해 남은 파일 건너뜀
```

중단 뒤에는 원자적 쓰기용 임시 파일을 지우고 종료합니다. 신호로 중단되었음을 알리는 종료 코드를 쓰는 관례가 있으며, 3장의 `ExitCode` 매핑에 이 경우를 더합니다.

### 흔한 실수

- 비동기 태스크 안 블로킹 호출: 다른 요청이 멈춘 듯 보입니다. `spawn_blocking`으로 옮깁니다.
- 동시성 무제한: 연결 오류와 "too many open files"가 납니다. `buffer_unordered`나 `Semaphore`로 상한을 둡니다.
- 작은 작업에 `par_iter` 남용: 파일이 몇 개뿐이면 오히려 느려집니다. 개수가 적으면 순차로 처리합니다.
- 병렬 출력 섞임: 줄이 엉킵니다. 결과를 모아 정렬한 뒤 출력합니다.
- Ctrl-C 후 정리 누락: 임시 파일이 남습니다. 플래그로 루프를 끝내고 정리 코드를 거쳐 종료합니다.

병렬 작업의 진행 표시는 8장, 실제 속도 향상의 측정은 11장에서 다룹니다.

## 6. 로깅과 진단

`ferret`의 검색 결과는 다른 명령으로 파이프되거나 스크립트에서 쓰입니다. 그래서 결과에 로그가 한 줄만 섞여도 받는 쪽이 깨집니다. 원칙은 하나입니다. 사용자가 받을 결과는 표준 출력(stdout)으로, 개발자와 운영자가 볼 진단은 표준 오류(stderr)로 보냅니다.

### tracing과 log

Rust 로깅의 출발점은 `log` 크레이트입니다. `log`는 매크로만 제공하는 퍼사드여서 라이브러리 생태계에 널리 퍼져 있습니다. `tracing`은 여기에 구조화된 필드와 span을 더합니다. span은 "파일 하나 검색" 같은 작업 단위를 표현하고, 그 안에서 난 이벤트가 어느 작업에 속하는지 함께 기록합니다. 역할도 나뉩니다. `tracing`은 `info!`, `debug!` 같은 매크로로 이벤트를 내고, `tracing-subscriber`는 `fmt` 레이어와 `EnvFilter`로 이벤트를 걸러 출력합니다. `log`로 기록하는 의존성의 메시지는 브리지(`tracing-log`)를 거쳐 같은 출력으로 모입니다.

라이브러리(`src/lib.rs`)는 이벤트만 내고, 구독자 초기화는 `main`에서 한 번만 합니다. 출력 대상은 기본값에 기대지 말고 stderr로 명시합니다.

### -v/-q와 RUST_LOG

2장에서 `ArgAction::Count`로 정의한 `-v`, `-q`를 수준으로 바꿉니다. 판단 기준은 이렇습니다. `RUST_LOG`가 설정되어 있으면 모듈 단위로 세밀하게 고른 값으로 보고 그대로 따릅니다. 없으면 플래그로 정합니다.

```rust
use tracing_subscriber::EnvFilter;

pub fn init_logging(verbose: u8, quiet: u8) {
    let level = match (quiet, verbose) {
        (q, _) if q > 0 => "error",
        (_, 0) => "warn",
        (_, 1) => "info",
        (_, 2) => "debug",
        _ => "trace",
    };
    // RUST_LOG가 있으면 우선 적용
    let filter = EnvFilter::try_from_default_env()
        .unwrap_or_else(|_| EnvFilter::new(format!("ferret={level}")));
    tracing_subscriber::fmt()
        .with_env_filter(filter)
        .with_writer(std::io::stderr) // 결과와 분리
        .init();
}
```

`ferret={level}`처럼 대상을 우리 크레이트로 좁히면 의존성 로그 소음이 줄어듭니다. `EnvFilter`를 쓰려면 `tracing-subscriber`의 `env-filter` 피처를 켭니다.

### span으로 작업 추적

`#[instrument]`는 함수 호출을 span으로 감쌉니다. 인자는 기본으로 필드가 되므로 파일 내용 같은 큰 값은 `skip`으로 뺍니다.

```rust
#[tracing::instrument(skip(content), fields(path = %path.display()))]
fn search_file(path: &Path, content: &str) -> usize {
    tracing::debug!("검색 시작");
    // ...
}
```

5장의 병렬 작업에서도 각 파일의 이벤트가 해당 span에 묶입니다.

### 버그 리포트용 진단 정보

`--version`의 상세판에는 커밋 해시, 빌드 타깃, 활성 피처를 넣습니다. `build.rs`에서 값을 구해 `cargo:rustc-env=FERRET_GIT_HASH=...`로 넘기고, 코드에서는 `env!`나 `option_env!`로 읽어 `#[command(long_version = ...)]`에 붙입니다. 환경 덤프 명령은 OS, 설정 파일 경로, `FERRET_`로 시작하는 환경 변수를 출력합니다. 이때 토큰 같은 비밀 값은 가립니다. 비밀 값을 받는 방식은 12장에서 다룹니다.

### 흔한 실수

- 로그가 stdout으로 나가 파이프 결과가 오염됨: `with_writer(std::io::stderr)`를 명시합니다.
- 라이브러리에서 구독자를 초기화하거나 두 번 초기화해 패닉이 남: 초기화는 `main`에만 둡니다.
- `-q`인데도 로그가 나옴: 셸에 남은 `RUST_LOG`가 이긴 경우입니다. 우선순위를 도움말에 적습니다.
- `RUST_LOG`가 무시됨: 필터를 만들기 전에 이벤트가 나갔거나 `env-filter` 피처가 빠졌습니다.
- 환경 덤프에 토큰이 그대로 노출됨: 이름에 `TOKEN`, `KEY`가 든 값은 가립니다.

로그와 진행 표시줄의 색상, 둘이 겹칠 때의 처리는 8장에서 이어 갑니다.

## 7. 테스트(단위, 통합, 스냅샷)

`ferret`은 이제 인자를 받고, 파일을 읽고, 결과를 출력합니다. 이 장에서는 그 동작을 테스트로 고정합니다. 출발점은 코드 구조입니다. 테스트하기 어려운 코드는 도구를 바꿔도 테스트하기 어렵습니다.

### 테스트하기 쉬운 구조

핵심 함수가 `println!`으로 직접 출력하면 테스트가 그 출력을 붙잡을 수 없습니다. 출력 대상을 `Write` 트레잇으로 받으면 문제가 풀립니다. 실제 실행에서는 표준 출력(stdout)의 lock을 넘기고, 테스트에서는 `Vec<u8>`을 넘겨 내용을 검사합니다. `main.rs`는 인자를 파싱해 `lib.rs`의 함수를 부르는 얇은 층으로 둡니다.

```rust
// src/lib.rs
use std::io::Write;

pub fn print_matches(lines: &[&str], pattern: &str, out: &mut impl Write) -> std::io::Result<usize> {
    let mut count = 0;
    for line in lines.iter().filter(|l| l.contains(pattern)) {
        writeln!(out, "{line}")?;
        count += 1;
    }
    Ok(count)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn 일치하는_줄만_출력합니다() {
        let mut buf = Vec::new();
        let n = print_matches(&["foo", "bar", "food"], "foo", &mut buf).unwrap();
        assert_eq!(n, 2);
        assert_eq!(String::from_utf8(buf).unwrap(), "foo\nfood\n");
    }
}
```

### 단위 테스트와 통합 테스트의 역할

단위 테스트는 같은 파일 안의 `#[cfg(test)] mod tests`에 둡니다. `use super::*`로 부모 모듈을 가져오므로 비공개 함수도 테스트합니다. 패턴 매칭과 요약 계산 같은 순수 로직은 여기서 빠르게 검증합니다. `cargo test print_matches`처럼 이름 일부를 주면 해당 테스트만 실행합니다.

`tests/` 디렉터리의 파일은 각각 별도 크레이트로 컴파일됩니다. 그래서 공개 API와 바이너리만 봅니다. 인자 처리, 종료 코드, 표준 오류(stderr) 내용처럼 바이너리 전체 동작은 여기서 실제로 실행해 확인합니다. `assert_cmd`가 바이너리를 실행하고, `predicates`가 출력 조건을 표현합니다. 테스트 전용 의존성은 `[dev-dependencies]`에 둡니다.

```toml
[dev-dependencies]
# 버전은 최신 버전 확인
assert_cmd = "2"
predicates = "3"
assert_fs = "1"
insta = "1"
```

### 바이너리 실행과 파일 시스템 픽스처

`ferret`은 파일을 찾는 도구이므로 테스트마다 격리된 디렉터리가 필요합니다. `assert_fs::TempDir`(또는 `tempfile::tempdir()`)은 테스트가 끝나면 디렉터리를 자동으로 지웁니다. `.current_dir(...)`로 실행 위치를 그 디렉터리에 고정합니다.

```rust
// tests/cli.rs
use assert_cmd::Command;
use assert_fs::prelude::*;
use predicates::prelude::*;

#[test]
fn 디렉터리에서_패턴을_찾습니다() {
    let dir = assert_fs::TempDir::new().unwrap();
    dir.child("a.txt").write_str("hello ferret\n").unwrap();

    Command::cargo_bin("ferret").unwrap()
        .current_dir(dir.path())
        .env_clear()
        .args(["search", "ferret", "."])
        .assert()
        .success()
        .stdout(predicate::str::contains("hello ferret"));
}

#[test]
fn 없는_경로는_실패합니다() {
    Command::cargo_bin("ferret").unwrap()
        .args(["search", "x", "no-such-dir"])
        .assert()
        .code(2)
        .stderr(predicate::str::contains("no-such-dir"));
}
```

`.write_stdin("...")`을 쓰면 `-`를 stdin으로 받는 경로도 검증합니다. 어떤 오류에 어떤 종료 코드를 붙일지는 3장에서 정했습니다. 여기서는 그 약속이 지켜지는지 `.code(n)`과 `.failure()`로 확인합니다.

### 스냅샷 테스트

도움말이나 요약 표처럼 긴 출력은 `contains`로 검사하기 번거롭습니다. `insta::assert_snapshot!`은 출력을 파일로 저장해 두고 이후 실행과 비교합니다. 첫 실행이나 출력이 바뀐 실행에서는 `.snap.new` 파일이 생기고 테스트가 실패합니다. `cargo insta review`로 차이를 하나씩 보고 승인하거나 거절합니다. 승인한 스냅샷 파일은 저장소에 커밋합니다. 임시 디렉터리 경로나 시각처럼 실행마다 바뀌는 값은 비교 전에 정규화하거나 insta의 필터로 가립니다.

```rust
#[test]
fn 요약_출력_형식() {
    let mut buf = Vec::new();
    ferret::print_matches(&["foo", "food"], "foo", &mut buf).unwrap();
    insta::assert_snapshot!(String::from_utf8(buf).unwrap());
}
```

### 흔한 실수

- **출력을 `println!`으로 직접 찍음**: 단위 테스트에서 결과를 확인할 수 없습니다. 출력 대상을 `Write`로 받도록 바꿉니다.
- **현재 디렉터리나 실제 홈 설정 파일에 의존**: 개발자 PC에서만 통과합니다. 임시 디렉터리와 `.current_dir(...)`로 위치를 고정하고, 설정 파일 경로를 명시합니다.
- **환경 변수가 결과를 흔듦**: `NO_COLOR`나 `RUST_LOG` 값에 따라 출력이 달라집니다. `.env_clear()` 후 필요한 값만 `.env(...)`로 넣습니다. 색상 처리 자체는 8장에서 다룹니다.
- **병렬 테스트가 같은 경로를 공유**: `cargo test`는 테스트를 병렬로 실행하므로 고정 경로를 쓰면 가끔 실패합니다. 테스트마다 새 임시 디렉터리를 만듭니다.
- **스냅샷을 검토 없이 일괄 승인**: 회귀가 그대로 기준이 됩니다. `cargo insta review`로 차이를 직접 확인합니다.

이 테스트들을 CI에서 자동으로 돌리는 구성은 10장에서 다룹니다.

## 8. 터미널 UI와 색상, 진행 표시

`ferret`의 검색 결과는 사람이 터미널에서 읽기도 하고, 다른 프로그램이 파이프로 받아 가기도 합니다. 이 장의 원칙은 하나입니다. 사람이 볼 때는 색과 진행 표시로 읽기 쉽게 만들고, 사람이 보지 않는 파이프나 CI에서는 장식을 빼고 조용히 동작합니다.

### 색상을 켜고 끄는 순서

색상 여부는 다음 순서로 정합니다. 명령줄의 `--color=always|never`가 가장 먼저입니다. 값이 `auto`이면 `NO_COLOR` 환경 변수가 비어 있지 않은 값으로 설정되었는지 보고, 설정되지 않았으면 출력 대상이 터미널인지로 판단합니다. 이 판단은 stdout과 stderr에 따로 해야 합니다. `ferret ... | less`처럼 stdout은 파이프이고 stderr는 터미널인 경우가 흔하기 때문입니다.

결정은 `main`에서 한 번만 하고, 결과를 출력 함수에 `bool`로 넘깁니다. 출력 함수마다 환경을 다시 살피면 규칙이 흩어집니다. 색상 크레이트는 `owo-colors`처럼 문자열에 메서드로 색을 입히는 것이 간단하고, 오류 메시지 스타일을 clap과 맞추려면 clap이 쓰는 `anstyle`을 고릅니다.

```rust
use std::io::IsTerminal;
use owo_colors::OwoColorize;

#[derive(Clone, Copy, clap::ValueEnum)]
pub enum ColorChoice { Auto, Always, Never }

// 색상 사용 여부를 한곳에서 결정합니다.
pub fn use_color(choice: ColorChoice, is_tty: bool) -> bool {
    match choice {
        ColorChoice::Always => true,
        ColorChoice::Never => false,
        ColorChoice::Auto => {
            let no_color = std::env::var_os("NO_COLOR")
                .is_some_and(|v| !v.is_empty());
            !no_color && is_tty
        }
    }
}

// 결정된 값만 받아 씁니다.
fn write_hit(out: &mut impl std::io::Write, path: &str, color: bool) -> std::io::Result<()> {
    if color { writeln!(out, "{}", path.cyan()) } else { writeln!(out, "{path}") }
}
```

호출하는 쪽에서는 `use_color(cli.color, std::io::stdout().is_terminal())`처럼 대상별로 따로 부릅니다.

### 터미널 너비

요약 줄을 화면에 맞추려면 `terminal_size` 같은 크레이트로 너비를 읽습니다. 파이프로 출력하면 너비를 얻지 못하므로 `COLUMNS` 환경 변수를 보고, 그것도 없으면 80 같은 고정값을 씁니다. 너비를 넘는 긴 경로는 앞부분을 `...`로 줄이되, stdout이 터미널이 아니면 줄이지 않고 원래 경로를 그대로 냅니다.

### 진행 표시와 프롬프트

`indicatif`의 `ProgressBar`는 기본으로 stderr에 그립니다. 결과 데이터는 stdout에 남기 때문에 리디렉션한 파일이 오염되지 않습니다. stderr가 터미널이 아니거나 `-q`가 주어지면 숨긴 진행 표시줄을 씁니다(`-q`의 정의와 로그 수준 연결은 2장과 6장에서 다뤘습니다).

```rust
let pb = if quiet || !std::io::stderr().is_terminal() {
    indicatif::ProgressBar::hidden()
} else {
    indicatif::ProgressBar::new(files.len() as u64)
};
for f in &files {
    // 검색 작업 후 한 칸 전진
    pb.inc(1);
}
pb.finish_and_clear();
```

진행 표시 중에 메시지를 내야 하면 `pb.println(...)`을 쓰거나 `pb.suspend(|| ...)` 안에서 출력해 화면이 깨지지 않게 합니다. 여러 작업을 동시에 보여 줄 때는 `MultiProgress`를 씁니다.

`dialoguer`의 확인·선택 프롬프트는 되돌릴 수 없는 작업에만 씁니다. stdin이 터미널이 아니면 묻지 않습니다. 대신 `--yes` 플래그가 있을 때만 진행하고, 없으면 오류로 끝냅니다. 그래야 CI 작업이 입력을 기다리며 멈추지 않습니다.

### ratatui가 필요한 경우

화면을 계속 갱신하거나 키 입력으로 항목을 고르는 전체 화면 인터페이스라면 `ratatui`를 검토합니다. 결과를 한 번 출력하고 끝나는 대부분의 CLI에는 그만한 복잡도가 필요 없습니다.

### 흔한 실수

- 파이프 출력에 ANSI 이스케이프 코드가 섞임: `auto`에서 stdout의 터미널 여부를 확인합니다.
- 진행 표시줄을 stdout에 그려 결과 파일이 깨짐: stderr에 그리고 터미널이 아니면 숨깁니다.
- `NO_COLOR`를 무시함: `auto` 판단에 넣습니다.
- CI에서 프롬프트가 멈춤: 비대화형이면 묻지 않고 `--yes` 또는 실패로 처리합니다.

자기 업데이트처럼 사용자 확인이 필요한 흐름은 9장에서 이 규칙을 그대로 따릅니다.

## 9. 외부 프로세스 호출과 서명된 업데이트

`ferret`은 검색 결과를 `git`이나 편집기에 넘기고, 언젠가는 자기 자신을 새 버전으로 바꿔야 합니다. 두 작업 모두 프로그램 바깥과 맞닿는 지점이라 입력을 그대로 믿으면 사고가 납니다.

### 셸을 거치지 않고 명령 실행하기

`std::process::Command`는 프로그램 이름과 인자를 따로 받습니다. `sh -c`에 문자열을 이어 붙이면 셸이 공백, 따옴표, `;`를 다시 해석합니다. 공백이 든 파일명은 둘로 쪼개지고, 악의적인 파일명은 명령 주입이 됩니다. 파이프나 글롭처럼 셸 기능이 꼭 필요할 때만 셸을 쓰고 그 이유를 주석으로 남깁니다. `arg`는 `Path`와 `OsStr`을 그대로 받으므로 비 UTF-8 파일명도 손실 없이 전달됩니다(4장 참고).

실행 방법은 목적에 따라 고릅니다. 종료 상태만 필요하면 `status()`, stdout과 stderr를 모두 모으려면 `output()`, 출력을 스트리밍하거나 자식의 stdin에 써야 하면 `spawn()`을 씁니다. 연결은 `Stdio::piped()`, `inherit()`, `null()`로 정합니다.

실패는 두 종류입니다. 명령을 찾지 못하면 `io::Error`가 오고, 실행은 됐지만 실패하면 `ExitStatus`가 0이 아닙니다. Unix에서 시그널로 끝난 프로세스는 `code()`가 `None`입니다.

```rust
use anyhow::{bail, Context, Result};
use std::path::Path;
use std::process::Command;

/// 파일의 마지막 커밋 요약을 가져옵니다.
pub fn last_commit(repo: &Path, file: &Path) -> Result<String> {
    let out = Command::new("git")
        .arg("-C").arg(repo)
        .args(["log", "-1", "--format=%h %s", "--"])
        .arg(file) // 셸 해석 없이 그대로 전달
        .output()
        .context("git을 실행하지 못했습니다")?;
    if !out.status.success() {
        let err = String::from_utf8_lossy(&out.stderr);
        match out.status.code() {
            Some(c) => bail!("git이 종료 코드 {c}로 실패했습니다: {err}"),
            None => bail!("git이 시그널로 종료되었습니다"),
        }
    }
    Ok(String::from_utf8_lossy(&out.stdout).trim().to_string())
}
```

표준 라이브러리의 `Command`에는 시간 제한이 없습니다. `spawn()` 뒤 `try_wait()`를 주기적으로 확인하다 기한을 넘기면 `kill()`하거나, 시간 제한을 제공하는 크레이트를 씁니다. 이미 비동기 런타임을 쓴다면 `tokio::process`와 `tokio::time::timeout`을 조합합니다(5장). 자식에게 넘길 환경은 `env`, `env_clear`, `current_dir`로 명시합니다. Windows의 배치 파일은 인자 해석 규칙이 달라 따로 시험합니다.

### 자기 업데이트 설계

`ferret self-update`는 네 단계로 나눕니다.

1. 확인: HTTPS로 최신 릴리스를 조회해 현재 버전과 비교합니다. 확인 빈도를 제한하고 끄는 옵션을 둡니다.
2. 다운로드: 실행 파일과 같은 디렉터리의 임시 파일에 받습니다.
3. 검증: 체크섬은 전송 중 손상만 잡습니다. 배포 서버가 침해되면 공격자는 체크섬 파일도 바꿉니다. 그래서 minisign이나 ed25519 서명을 검증합니다. 공개 키는 바이너리에 내장하고, 개인 키는 릴리스 쪽에만 둡니다.
4. 교체: 실행 권한을 설정한 뒤 rename으로 바꿉니다.

검증이 끝나기 전에는 내려받은 파일을 실행하거나 압축을 풀지 않습니다. 어느 단계에서 실패해도 기존 바이너리는 그대로 남아야 합니다. Windows는 실행 중인 파일을 덮어쓸 수 없어 기존 파일 이름을 먼저 바꿔 둡니다. `self_update`, `self-replace` 같은 크레이트가 이 부분을 대신하므로 동작을 확인하고 고릅니다. 서명 파일을 만들어 올리는 쪽은 10장에서 다룹니다.

```rust
pub fn self_update(rel: &Release) -> Result<()> {
    let exe = std::env::current_exe().context("실행 파일 경로를 알 수 없습니다")?;
    let dir = exe.parent().context("실행 파일 디렉터리가 없습니다")?;
    // 같은 파일 시스템에 임시 파일 생성
    let mut tmp = tempfile::NamedTempFile::new_in(dir)
        .context("설치 경로에 쓸 수 없습니다. 권한을 확인하십시오")?;
    download(&rel.binary_url, tmp.as_file_mut())?;
    let sig = download_bytes(&rel.signature_url)?;
    // 서명 검증 전에는 실행하지 않음
    verify_signature(tmp.path(), &sig, PUBLIC_KEY)
        .context("서명 검증에 실패해 업데이트를 중단합니다")?;
    set_executable(tmp.path())?;
    tmp.persist(&exe).context("실행 파일 교체 실패")?; // 원자적 교체
    Ok(())
}
```

Homebrew, 배포판 패키지, `cargo install`로 설치한 경우는 자기 업데이트를 끄고 해당 관리자의 명령을 안내합니다. 덮어쓰면 관리자의 기록과 실제 파일이 어긋납니다. 패키저가 피처 플래그나 환경 변수로 기능을 끌 수 있게 하고, 실행 경로로도 판단합니다.

### 흔한 실수

- 공백 파일명에서 실패하거나 주입 위험이 있음: `sh -c` 문자열 결합 대신 `arg`로 넘깁니다.
- 실패한 명령을 성공으로 처리함: `status.success()`를 확인합니다.
- 자식 프로세스가 멈춤: 두 파이프를 모두 읽도록 `output()`이나 스레드를 씁니다.
- 체크섬만 검증함: 내장 공개 키로 서명을 검증합니다.
- 업데이트 뒤 패키지 관리자가 꼬임: 관리자 설치본에서는 기능을 끕니다.

## 10. 빌드와 크로스 컴파일과 배포

이제 `ferret`을 개발 머신 밖으로 내보냅니다. 릴리스 빌드 설정을 정하고, 여러 플랫폼용 바이너리를 만들고, 배포 채널을 고릅니다.

### 릴리스 프로필

```toml
[profile.release]
lto = true           # 크레이트 경계를 넘는 최적화, 컴파일 시간 증가
codegen-units = 1    # 최적화 기회 증가, 병렬 컴파일 감소
strip = true         # 심볼 제거로 크기 감소, 디버깅 정보 손실
panic = "abort"      # 되감기 없음, Drop 정리 생략

[profile.dist]
inherits = "release" # 배포 전용 프로필
```

이 조합은 대체로 바이너리를 작고 빠르게 만들지만 빌드가 느려집니다. 일상 개발의 `--release` 빌드까지 느려지는 것이 싫으면 위 설정을 `dist` 같은 커스텀 프로필에만 두고 `cargo build --profile dist`로 배포용만 만듭니다. 실제 크기와 속도 차이를 재는 법은 11장에서 다룹니다.

### 타깃 트리플과 크로스 컴파일

타깃 트리플은 아키텍처-벤더-OS-환경 순서입니다. `x86_64-unknown-linux-musl`, `aarch64-apple-darwin`, `x86_64-pc-windows-msvc`가 대표 예입니다. 표준 라이브러리는 `rustup target add <트리플>`로 추가합니다.

실제 장애물은 링커와 C 의존성입니다. OpenSSL처럼 시스템 라이브러리에 링크하는 크레이트가 있으면 타깃용 C 툴체인이 필요해집니다. HTTP 클라이언트에서 rustls 같은 순수 Rust 대안을 고르면 크로스 컴파일이 훨씬 쉬워집니다. 그래도 링커 문제가 남으면 컨테이너 안에서 빌드하는 `cross`나 zig를 링커로 쓰는 `cargo-zigbuild`를 씁니다. musl 타깃으로 정적 링크하면 glibc 버전 의존이 사라져 오래된 리눅스에서도 실행됩니다. 다만 musl 기본 메모리 할당기가 느릴 수 있으므로 측정해 보고 필요하면 대체 할당기를 고려합니다.

### CI 매트릭스 빌드

```yaml
on:
  push:
    tags: ["v*"]
jobs:
  build:
    strategy:
      matrix:
        include:
          - { os: ubuntu-latest, target: x86_64-unknown-linux-musl }
          - { os: macos-latest, target: aarch64-apple-darwin }
          - { os: windows-latest, target: x86_64-pc-windows-msvc }
    runs-on: ${{ matrix.os }}
    steps:
      - uses: actions/checkout@v4   # 최신 버전 확인
      - run: rustup target add ${{ matrix.target }}
      - run: cargo test
      - run: cargo build --profile dist --target ${{ matrix.target }}
      # 아카이브(tar.gz/zip)와 SHA-256 체크섬 생성 후 릴리스에 업로드
```

체크섬 파일과 minisign 등의 서명 파일도 같은 단계에서 만들어 올립니다. 이 파일을 검증하는 클라이언트 쪽은 9장에서 다뤘습니다. `cargo-dist`는 이런 워크플로, 아카이브, 설치 스크립트 생성을 대신해 줍니다. 손이 덜 가지만, 직접 작성한 워크플로보다 세부 조정의 자유는 줄어듭니다.

### 배포 채널

| 채널 | 사용자층 | 유지 비용 |
|---|---|---|
| crates.io + `cargo install` | Rust 사용자, 사용자 쪽 컴파일 | 낮음 |
| Homebrew tap | macOS, 리눅스 사용자 | 포뮬러 갱신 |
| deb/rpm 저장소 | 배포판 사용자 | 패키징 작업 큼 |
| GitHub Releases 아카이브 | 누구나, `cargo binstall` 호환 | CI가 처리 |

crates.io에 올리기 전에는 Cargo.toml에 `description`, `license`, `repository`를 채우고, `include`/`exclude`로 패키지 내용을 정한 뒤 `cargo publish --dry-run`으로 점검합니다.

### 자동완성과 man 페이지

2장의 `Cli` 정의를 그대로 재사용합니다. 숨은 서브커맨드로 런타임에 생성하는 방식이 `build.rs` 방식보다 단순합니다.

```rust
use clap::CommandFactory;
// ferret completions bash 같은 숨은 서브커맨드에서 호출
let mut cmd = Cli::command();
clap_complete::generate(shell, &mut cmd, "ferret", &mut std::io::stdout());
clap_mangen::Man::new(Cli::command()).render(&mut std::io::stdout())?;
```

CI에서 이 출력을 파일로 저장해 아카이브에 넣습니다.

### 흔한 실수

- 오래된 서버에서 glibc 오류로 실행 실패: musl 타깃이나 오래된 glibc 기준으로 빌드합니다.
- OpenSSL 때문에 크로스 빌드 실패: rustls 같은 순수 Rust 대안으로 바꿉니다.
- `panic = "abort"` 뒤 임시 파일 정리 코드가 실행되지 않음: 정리를 panic에 기대지 말고 3장의 방식대로 오류로 처리합니다.
- 체크섬 없이 아카이브만 배포: 체크섬과 서명 파일을 함께 올립니다.
- 손으로 쓴 자동완성 파일이 실제 인자와 어긋남: `clap_complete`로 생성합니다.

버전 번호와 릴리스 운영 절차는 13장, 의존성 보안 점검은 12장에서 다룹니다.

## 11. 성능 측정과 최적화

`ferret`이 느리다고 느껴질 때 짐작으로 코드부터 고치면 엉뚱한 곳을 다듬기 쉽습니다. 이 장의 원칙은 하나입니다. 먼저 측정하고, 고친 뒤 다시 측정합니다.

### 측정 먼저: 범위에 맞는 도구

측정은 항상 `--release` 빌드로 합니다. 디버그 빌드는 최적화가 꺼져 있어 병목 위치가 실제와 다르게 보입니다. 같은 입력과 같은 조건에서 여러 번 반복해 비교합니다. 도구는 범위에 따라 고릅니다.

- 명령 전체의 실행 시간: `hyperfine`
- 함수 단위 핫 경로: `criterion`
- 시간이 어디서 쓰이는지: `cargo flamegraph`/`perf`

`hyperfine`은 워밍업 실행 뒤 여러 번 반복해 평균과 편차를 보여 줍니다. 이전 버전, 현재 버전, 다른 도구를 나란히 비교할 때 편리합니다.

```sh
hyperfine --warmup 3 \
  './ferret-old search TODO src' \
  './target/release/ferret search TODO src' \
  'grep -rn TODO src'
```

`criterion` 벤치마크는 1장에서 만든 `benches/` 디렉터리에 둡니다. 기본 테스트 하네스를 끄려면 `harness = false`가 필요합니다.

```toml
[dev-dependencies]
criterion = "*" # 최신 버전 확인

[[bench]]
name = "matcher"
harness = false
```

```rust
use criterion::{criterion_group, criterion_main, Criterion};
use std::hint::black_box;

fn bench_match(c: &mut Criterion) {
    let line = "fn main() { // TODO: 정리 }";
    // black_box로 컴파일러가 결과를 버리지 못하게 막음
    c.bench_function("match_line", |b| {
        b.iter(|| ferret::match_line(black_box(line), black_box("TODO")))
    });
}

criterion_group!(benches, bench_match);
criterion_main!(benches);
```

`criterion`은 이전 실행 결과와 비교해 변화가 통계적으로 의미 있는지 알려 줍니다. 잡음 범위 안의 차이는 개선으로 보지 않습니다.

어디를 고칠지 모를 때는 `cargo flamegraph`로 플레임 그래프를 그립니다. Linux에서는 `perf`를 기반으로 동작합니다. 가로로 넓은 막대일수록 그 함수가 시간을 많이 씁니다. 함수 이름을 제대로 보려면 디버그 심볼이 필요합니다.

### 흔한 병목과 고치는 법

측정에서 자주 드러나는 병목은 몇 가지로 모입니다.

- 반복문 안의 `String`/`Vec` 할당과 `clone`: 빌림으로 넘기고, 버퍼를 루프 밖에서 만들어 `clear()` 후 재사용합니다.
- 줄마다 `println!`: 호출마다 stdout을 잠급니다. 4장에서 본 대로 `stdout().lock()`을 `BufWriter`로 감싸 `writeln!`으로 씁니다.
- 루프 안 `Regex::new`: 정규식 컴파일은 비쌉니다. 한 번 컴파일해 재사용합니다.

```rust
use regex::Regex;
use std::sync::LazyLock;

// 처음 쓸 때 한 번만 컴파일
static TODO_RE: LazyLock<Regex> =
    LazyLock::new(|| Regex::new(r"TODO|FIXME").unwrap());
```

하나를 고칠 때마다 같은 명령으로 다시 측정해 효과를 확인합니다. 병렬화는 5장의 설계를 따르고 여기서는 다루지 않습니다.

### 시작 시간과 바이너리 크기

짧게 끝나는 CLI에서는 시작 시간이 전체 실행 시간의 큰 몫을 차지합니다. `hyperfine './target/release/ferret --help'`처럼 거의 일하지 않는 실행을 재면 시작 비용만 보입니다. 설정 로딩이나 큰 테이블 생성처럼 무거운 초기화는 실제로 쓰는 경로에서만 실행되도록 미룹니다.

바이너리 크기는 주로 의존성 수와 켜진 피처가 키웁니다. `cargo bloat`로 어떤 크레이트와 함수가 크기를 차지하는지 확인하고, 필요 없는 의존성을 빼거나 `default-features = false`로 피처를 줄입니다. 릴리스 프로필 설정이 크기와 속도에 주는 영향은 10장을 참고합니다.

### 흔한 실수

- 디버그 빌드로 측정: 결과가 실제와 다릅니다. `--release`로 빌드해 잽니다.
- 측정 없이 최적화: 코드만 복잡해집니다. 플레임 그래프로 병목을 먼저 찾습니다.
- 벤치마크 결과가 0에 가까움: 컴파일러가 계산을 없앤 것입니다. 입력과 결과를 `black_box`로 감쌉니다.
- 줄마다 `println!`: 출력이 많을수록 느려집니다. 잠근 stdout을 `BufWriter`로 감쌉니다.
- 루프 안 정규식 컴파일: 매 줄 컴파일 비용을 냅니다. 루프 밖이나 `LazyLock`으로 옮깁니다.

## 12. 보안과 의존성 관리

CLI 도구는 사용자 권한으로 사용자 파일과 비밀 값을 다룹니다. 그래서 `ferret`처럼 작은 도구도 의존성 사슬과 입력 처리가 공격 경로가 됩니다. 이 장은 공급망 쪽을 먼저 보고, 이어서 코드 쪽 방어를 봅니다.

### 의존성 줄이기와 점검 도구

크레이트를 하나 더할 때는 유지 상태와 전이 의존성 수를 따집니다. 꼭 써야 하면 `default-features = false`로 필요한 피처만 켭니다. 바이너리 크레이트는 `Cargo.lock`을 커밋합니다. 그래야 빌드를 재현할 수 있고, 사용자도 `cargo install --locked`로 같은 의존성을 받습니다.

알려진 취약점은 `cargo-audit`이 RustSec 권고 데이터베이스와 대조해 찾습니다. `cargo-deny`는 취약점 권고에 더해 라이선스, 중복·금지 크레이트, 의존성 출처까지 점검합니다.

```toml
# deny.toml 일부
[licenses]
allow = ["MIT", "Apache-2.0"]

[bans]
multiple-versions = "warn"   # 중복 버전은 경고
deny = [{ name = "openssl" }] # 금지 크레이트

[sources]
unknown-registry = "deny"
```

두 도구가 "알려진 문제"를 찾는다면 `cargo-vet`은 "사람이 검토했는가"를 기록합니다. 검토 결과를 저장소에 남기고 다른 조직의 검토를 신뢰 목록으로 가져와 공유합니다. 의존성이 많고 팀 단위로 관리할 때 도입을 검토합니다.

### unsafe, 경로, 임시 파일

직접 `unsafe`를 쓸 일이 없다면 `src/lib.rs`와 `src/main.rs`에 `#![forbid(unsafe_code)]`를 둡니다. 경로는 사용자 입력을 결합할 때 위험합니다. `..`나 절대 경로가 섞이면 의도한 범위 밖을 읽거나 씁니다.

```rust
use std::{io, path::{Path, PathBuf}};

// 입력 경로가 root 밖으로 나가지 않는지 확인합니다.
pub fn within_root(root: &Path, input: &Path) -> io::Result<PathBuf> {
    let root = root.canonicalize()?;
    let full = root.join(input).canonicalize()?; // 링크와 ..을 풂
    if full.starts_with(&root) {
        Ok(full)
    } else {
        Err(io::Error::new(io::ErrorKind::PermissionDenied, "루트 밖 경로"))
    }
}
```

이 검사도 검사와 사용 사이에 파일이 바뀌는 경쟁 조건(TOCTOU)은 막지 못합니다. 심볼릭 링크는 기본값을 "따라가지 않음"으로 정하고, `symlink_metadata`나 `walkdir`·`ignore`의 링크 추적 옵션으로 명시적으로 켭니다. 임시 파일은 `/tmp`에 고정 이름으로 만들지 않고 `tempfile` 크레이트로 만듭니다.

### 비밀 값 받기

명령줄 인자로 받은 토큰은 프로세스 목록(`ps`)과 셸 기록에 남습니다. 토큰은 환경 변수, 권한을 확인한 파일, stdin으로 받습니다.

```rust
#[derive(clap::Args)]
pub struct Auth {
    /// 토큰을 읽을 파일(토큰 값 자체는 인자로 받지 않음)
    #[arg(long, env = "FERRET_TOKEN_FILE")]
    pub token_file: Option<std::path::PathBuf>,
}

// 파일이 없으면 환경 변수에서 읽습니다.
pub fn load_token(auth: &Auth) -> anyhow::Result<Option<String>> {
    if let Some(p) = &auth.token_file {
        return Ok(Some(std::fs::read_to_string(p)?.trim().to_owned()));
    }
    Ok(std::env::var("FERRET_TOKEN").ok())
}
```

토큰 값을 `env`로 연동하는 옵션을 둔다면 `hide_env_values = true`로 `--help`에 값이 드러나지 않게 합니다. 로그와 오류 메시지에도 토큰을 넣지 않습니다. 업데이트 파일의 서명 검증은 9장의 방식을 따릅니다.

### 퍼징

`cargo-fuzz`는 libFuzzer 기반이고 nightly 툴체인이 필요합니다. 패턴 파서처럼 외부 입력을 처음 받는 함수에 fuzz target을 둡니다.

```rust
#![no_main]
use libfuzzer_sys::fuzz_target;

fuzz_target!(|data: &[u8]| {
    if let Ok(s) = std::str::from_utf8(data) {
        let _ = ferret::parse_pattern(s); // panic 여부만 확인
    }
});
```

### 흔한 실수

- 토큰을 `--token` 인자로 받음: `ps`에 값이 보입니다. 환경 변수나 파일로 바꿉니다.
- `Cargo.lock` 미커밋: 빌드마다 의존성이 달라집니다. 커밋하고 `--locked`를 안내합니다.
- 기본 피처를 전부 켬: 의존성과 공격 면이 늘어납니다. `default-features = false`를 씁니다.
- 심볼릭 링크를 무조건 따라감: 검색 범위 밖 파일을 읽습니다. 기본값을 끄고 옵션으로 켭니다.

의존성 갱신 주기와 릴리스 절차는 13장에서 유지보수 체크리스트로 묶습니다.

## 13. 유지보수와 릴리스 운영

10장에서 배포한 뒤에도 할 일은 남습니다. 사용자의 스크립트와 CI가 `ferret`의 명령줄 동작에 의존하기 때문입니다. 유지보수의 핵심은 무엇을 깨면 안 되는지 정하고 지키는 일입니다.

### 공개 인터페이스와 시맨틱 버저닝

CLI의 공개 인터페이스는 플래그와 서브커맨드 이름, 기본값, 출력 형식, 종료 코드의 의미, 환경 변수, 설정 파일 키입니다. 이 목록을 문서로 적어 두면 그 자체가 변경 검토의 기준이 됩니다. 시맨틱 버저닝도 이 인터페이스를 기준으로 적용합니다. 인터페이스를 깨는 변경은 메이저, 새 플래그나 출력 필드 추가는 마이너, 버그 수정은 패치입니다. 0.x 단계에서는 마이너 번호를 깨는 변경에 쓰는 관례가 흔합니다. `src/lib.rs`를 crates.io에 공개하면 라이브러리 API도 semver 대상이 됩니다. 공개하지 않을 생각이면 내부용이라고 문서에 밝혀 둡니다.

### 기계용 출력과 지원 중단

사람용 출력의 문구는 바꿔도 됩니다. 대신 사람용 출력을 파싱하지 말라고 안내합니다. `--json` 같은 기계용 출력은 계약입니다. 스키마 버전 필드를 두고, 필드 추가만 허용하며 삭제와 의미 변경은 피합니다. 7장의 insta 스냅샷 테스트가 의도하지 않은 형식 변경을 잡아 줍니다.

```rust
use serde::Serialize;

#[derive(Serialize)]
pub struct JsonReport {
    pub schema_version: u32, // 깨는 변경 때만 올림
    pub matches: Vec<JsonMatch>,
}

#[derive(Serialize)]
pub struct JsonMatch {
    pub path: String,
    pub line: u64,
}
```

플래그를 바꿀 때는 바로 지우지 않습니다. 옛 이름을 숨긴 별칭으로 남기고 표준 오류(stderr)로 경고합니다.

```rust
#[derive(clap::Parser)]
pub struct Cli {
    // 새 이름. 옛 이름 --ignore-case는 숨긴 별칭으로 유지
    #[arg(short = 'i', long = "case-insensitive", alias = "ignore-case")]
    pub case_insensitive: bool,
}
```

옛 이름이 쓰였는지 알아야 경고할 수 있으므로, 옛 플래그를 `hide = true`인 별도 인자로 두고 값이 들어오면 `eprintln!`으로 경고하는 방법도 있습니다. 제거 시점은 CHANGELOG에 미리 알립니다.

### CHANGELOG, 릴리스 자동화, MSRV

CHANGELOG는 Keep a Changelog 형식처럼 추가, 변경, 지원 중단, 제거, 수정, 보안으로 나눕니다. 커밋 메시지를 Conventional Commits로 쓰면 자동 생성이 쉬워집니다. release-plz는 CI에서 릴리스 PR을 만들어 버전 올림과 CHANGELOG 갱신, 게시를 처리합니다. cargo-release는 로컬에서 버전 변경, 태그, 게시를 실행합니다. 리뷰를 거치는 팀 흐름이면 release-plz, 혼자 관리하면 cargo-release가 맞습니다. MSRV는 Cargo.toml의 `rust-version` 필드로 밝히고, CI에서 그 버전으로 빌드합니다. MSRV를 올리는 일을 마이너로 볼지 메이저로 볼지도 정책으로 정합니다.

### 버그 리포트 받기

`.github/ISSUE_TEMPLATE`에 버그 리포트 양식을 둡니다. 6장의 `ferret --version` 상세 출력, OS, 설치 채널, 재현 명령, `RUST_LOG=debug`로 얻은 로그를 요청합니다.

### 흔한 실수

- 사람용 출력 문구를 바꿨더니 사용자 스크립트가 깨집니다. `--json`을 제공하고 그것을 쓰라고 안내합니다.
- 종료 코드 의미를 조용히 바꿉니다. 종료 코드를 공개 인터페이스 문서에 올리고 바꾸면 메이저로 다룹니다.
- 지원 중단 경고를 stdout에 출력해 파이프 결과가 오염됩니다. 경고는 stderr로만 보냅니다.
- CHANGELOG를 릴리스 직전에 몰아 써서 항목이 빠집니다. 변경을 병합할 때 함께 적습니다.
- MSRV를 밝히지 않아 의존성 갱신으로 사실상 올라갑니다. `rust-version`을 적고 CI로 검증합니다.

### 장기 유지보수 체크리스트

- 공개 인터페이스 문서가 최신 상태인지
- 기계용 출력의 스키마 버전과 스냅샷 테스트가 있는지
- 지원 중단 항목과 제거 예정 버전이 CHANGELOG에 있는지
- `rust-version`과 MSRV 빌드 작업이 CI에 있는지
- 릴리스 자동화가 태그, 게시, 아티팩트까지 이어지는지
- 이슈 템플릿이 필요한 진단 정보를 요청하는지
- 의존성 갱신과 12장의 보안 점검을 주기적으로 실행하는지

## 부록: 확인 필요 항목

- Cargo.toml 예제의 `edition` 값: 현재 `cargo new`가 생성하는 기본 edition을 Cargo 공식 문서에서 확인
- Cargo.toml 예제의 `repository` URL은 자리 표시용 예시이므로 실제 저장소 주소로 바꿀지 확인
- `toml`, `directories` 크레이트의 현재 메이저 버전을 crates.io에서 확인
- `Option<bool>` 필드를 clap derive가 값을 요구하는 옵션으로 처리하는지 clap 공식 문서(derive 레퍼런스)에서 확인
- sysexits 값(EX_USAGE 64, EX_DATAERR 65, EX_NOINPUT 66, EX_SOFTWARE 70, EX_IOERR 74, EX_CONFIG 78)을 sysexits.h 원문에서 확인
- grep 종료 코드 0/1/2 관례를 GNU grep 매뉴얼에서 확인
- clap 인자 오류 시 종료 코드 2를 clap 문서(Error::exit)에서 확인
- panic 시 종료 코드 101을 Rust 표준 라이브러리 문서에서 확인
- main이 Err를 반환할 때 종료 코드 1인지 std::process::Termination 문서에서 확인
- `tokio` 피처 이름(`macros`, `rt`, `rt-multi-thread`, `signal`, `sync`)을 tokio 공식 문서에서 확인
- Cargo.toml 예제의 `rayon`, `tokio`, `futures`, `ctrlc` 메이저 버전을 crates.io에서 확인
- `#[tokio::main]`의 기본 런타임이 멀티스레드인지(`rt-multi-thread` 피처 필요 여부) tokio 문서에서 확인
- tracing-subscriber fmt의 기본 출력 대상(stdout인지)을 tracing-subscriber 문서에서 확인
- log 기록을 tracing으로 넘기는 브리지(tracing-log, fmt의 기본 피처 포함 여부)를 tracing-subscriber/tracing-log 문서에서 확인
- EnvFilter 사용에 필요한 피처 이름 `env-filter`를 tracing-subscriber Cargo 피처 목록에서 확인
- clap derive의 `#[command(long_version = ...)]` 사용 가능 여부를 clap 문서에서 확인
- `[dev-dependencies]` 예제의 메이저 버전(assert_cmd 2, predicates 3, assert_fs 1, insta 1)이 현재 최신인지 crates.io에서 확인
- 예제의 "없는 경로" 종료 코드 2가 3장의 종료 코드 매핑과 일치하는지 3장 본문과 대조해 확인
- `Command::cargo_bin`이 현재 assert_cmd 버전에서 권장 API인지(지원 중단 여부) assert_cmd 문서에서 확인
- NO_COLOR 규약 문구(값이 비어 있지 않으면 색을 끈다는 조건)를 no-color.org에서 확인
- owo-colors `OwoColorize`, indicatif `ProgressBar::hidden`/`suspend`/`println`/`finish_and_clear`, dialoguer `Confirm` API 이름을 각 크레이트 최신 문서에서 확인
- indicatif의 기본 출력 대상이 stderr인지 문서에서 확인
- Windows 터미널의 ANSI 색상 지원 처리 방식(본문에서 생략함, 필요 시 추가)을 확인
- `self_update`, `self-replace` 크레이트의 이름과 Windows 실행 파일 교체 동작을 crates.io와 각 문서에서 확인
- minisign/ed25519 서명 검증에 쓸 Rust 크레이트(예: `minisign-verify`, `ed25519-dalek`)와 API를 각 크레이트 문서에서 확인한 뒤 `verify_signature` 예제 구체화 여부 결정
- Windows에서 `Command`로 `.bat`/`.cmd` 실행 시 인자 이스케이프 규칙을 Rust 표준 라이브러리 문서에서 확인
- 시간 제한 크레이트(`wait-timeout` 등) 이름과 API를 crates.io에서 확인
- `NamedTempFile::persist`가 Windows에서 실행 중인 파일 대상 rename 시 실패하는지 `tempfile` 문서에서 확인
- `actions/checkout`의 최신 메이저 버전을 GitHub Marketplace에서 확인
- `cargo-dist`가 자동화하는 범위(설치 스크립트, Homebrew 포뮬러 생성 등)와 현재 도구 이름을 공식 문서에서 확인
- `cross`(컨테이너 필요)와 `cargo-zigbuild`(glibc 버전 지정 가능 여부)의 동작 세부를 각 저장소 README에서 확인
- `cargo binstall`이 GitHub Releases 아카이브를 찾는 이름 규칙을 cargo-binstall 문서에서 확인
- `clap_mangen::Man::render`, `clap_complete::generate` 시그니처를 docs.rs에서 확인
- `cargo bloat`(cargo-bloat) 도구 이름과 사용법을 crates.io 또는 저장소 README에서 확인
- `std::sync::LazyLock`이 안정화된 Rust 버전과 프로젝트 MSRV가 맞는지 Rust 릴리스 노트에서 확인
- `criterion`에서 `std::hint::black_box` 사용 권장 여부와 최신 메이저 버전을 criterion 문서에서 확인
- cargo-deny `deny.toml`의 `[licenses] allow`, `[bans] multiple-versions`/`deny`, `[sources] unknown-registry` 키 이름이 최신 cargo-deny 문서와 맞는지 확인
- `cargo-vet`의 신뢰 공유(다른 조직 검토 가져오기) 동작 설명이 공식 문서와 맞는지 확인
- 의존성 unsafe 사용 점검 도구(`cargo-geiger` 등)를 언급할지 공식 저장소에서 유지 상태 확인
- `cargo-fuzz`가 여전히 nightly 툴체인을 요구하는지 cargo-fuzz 문서에서 확인
- release-plz와 cargo-release가 각각 수행하는 작업 범위(릴리스 PR 생성, 게시, 태그 등)를 각 도구 공식 문서에서 확인
- 0.x 단계에서 마이너 번호를 깨는 변경에 쓰는 관례가 Cargo semver 해석과 일치하는지 Cargo 문서에서 확인

