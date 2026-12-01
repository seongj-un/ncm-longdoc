# Rust로 만드는 CLI 도구 개발 실무 핸드북

## 1. Rust로 CLI를 만드는 이유와 프로젝트 시작

이 책은 `mytool`이라는 작은 도구를 예제로 씁니다. 파일을 읽어 패턴을 찾고 결과를 요약하는 도구입니다. 이 장에서는 먼저 Rust를 고를 이유와 그 대가를 따져 보고, 그다음 `mytool`의 프로젝트 골격을 세웁니다.

### Rust를 고르는 이유와 대가

첫째 이유는 배포입니다. Rust는 실행에 필요한 것을 바이너리 하나에 담기 때문에 사용자가 런타임을 따로 설치하지 않아도 됩니다. 이 점은 Go와 같고, 인터프리터와 패키지 설치가 필요한 Python이나 Node.js와는 다릅니다. 둘째, 인터프리터나 VM을 띄우지 않으므로 시작 시간이 짧습니다. 셸 스크립트 안에서 수없이 호출되는 도구라면 이 차이가 쌓입니다. 셋째, 타입 시스템과 `Result`가 잘못된 입력과 실패 경로를 컴파일 시점에 드러냅니다. 처리하지 않은 오류가 있으면 빌드 단계에서 경고나 오류로 알 수 있습니다.

대가도 분명합니다. 컴파일 시간이 길고, 의존성이 늘수록 더 길어집니다. 소유권과 빌림 검사기에 익숙해지기까지 시간이 걸립니다. 그래서 한 번 쓰고 버릴 짧은 스크립트나 혼자만 쓰는 자동화라면 익숙한 다른 언어가 낫습니다. 여러 사람에게 배포하고 오래 유지할 도구일 때 Rust의 장점이 비용을 넘어섭니다.

### `cargo new`로 시작하기

```bash
cargo new mytool
cd mytool
# 생성된 구조
# mytool/
# ├── Cargo.toml
# └── src/
#     └── main.rs
```

`cargo new`는 바이너리 크레이트 하나를 가진 Cargo 패키지를 만듭니다. 여기에 `src/lib.rs`를 직접 추가해 라이브러리 크레이트를 함께 둡니다. 기능이 커지면 `src/search.rs`, `src/summary.rs`처럼 모듈 파일을 나누고, 통합 테스트용 `tests/` 디렉터리를 둡니다. 테스트 구성은 7장에서 다룹니다.

### lib.rs와 main.rs 나누기

핵심 로직은 `lib.rs`에 두고, `main.rs`는 프로세스 경계만 맡는 얇은 층으로 둡니다. `main.rs`는 인자를 받아 라이브러리의 `run` 함수를 부르고, 그 결과를 종료 코드(exit code)로 바꾸는 일만 합니다.

```rust
// src/lib.rs
pub struct Config {
    pub pattern: String,
}

pub fn run(config: &Config) -> Result<(), String> {
    if config.pattern.is_empty() {
        return Err("패턴이 비어 있습니다".to_string());
    }
    // 파일을 읽고 패턴을 찾아 요약하는 로직이 들어갈 자리입니다.
    Ok(())
}
```

```rust
// src/main.rs
use std::process::ExitCode;

fn main() -> ExitCode {
    // 인자 파싱은 2장에서 clap으로 바꿉니다.
    let pattern = std::env::args().nth(1).unwrap_or_default();
    let config = mytool::Config { pattern };

    match mytool::run(&config) {
        Ok(()) => ExitCode::SUCCESS,
        Err(e) => {
            eprintln!("mytool: {e}");
            ExitCode::FAILURE
        }
    }
}
```

이렇게 나누면 로직을 프로세스 실행 없이 함수 단위로 테스트할 수 있고, 같은 로직을 다른 프로그램에서 재사용하기도 쉽습니다. 인자 파싱은 2장, 오류 타입과 종료 코드 설계는 3장에서 다룹니다.

### Cargo.toml 기본 메타데이터

```toml
[package]
name = "mytool"
version = "0.1.0"
edition = "2021"
description = "파일에서 패턴을 찾아 요약하는 CLI 도구"
license = "MIT OR Apache-2.0"
repository = "https://github.com/example/mytool"
readme = "README.md"
keywords = ["cli", "search", "grep"]
categories = ["command-line-utilities"]
```

`name`은 패키지 이름이면서 기본 바이너리 이름입니다. crates.io에 게시하려면 `description`과 `license`가 있어야 하고, 나머지 항목은 검색과 소개에 쓰입니다.

### 흔한 실수

- 모든 로직을 `main.rs`에 몰아넣어 테스트와 재사용이 어려워지는 실수
- `description`, `license`를 빠뜨려 crates.io 게시 단계에서 막히는 실수
- 패키지 이름과 바이너리 이름을 혼동하는 실수. 다르게 하려면 `[[bin]]`의 `name`으로 명시합니다.
- 바이너리 프로젝트에서 `Cargo.lock`을 무시 목록에 넣는 실수. 이유는 12장에서 다룹니다.

## 2. 인자 파싱(clap)과 설정 파일

1장에서 얇게 남겨 둔 `main.rs`의 인자 처리 자리를 이제 채웁니다. Rust에서는 clap 크레이트가 사실상 표준이며, 특히 derive API를 쓰면 구조체 하나로 인터페이스 전체를 선언합니다.

### clap derive로 인터페이스 선언하기

Python의 argparse나 Go의 cobra가 코드로 파서를 조립한다면, clap derive는 타입에 속성을 붙여 선언합니다. 필드 타입이 곧 검증 규칙이 되고, 도움말과 오류 메시지도 함께 생성됩니다.

```toml
[dependencies]
clap = { version = "4", features = ["derive", "env"] }
serde = { version = "1", features = ["derive"] }
toml = "x.y" # 버전 확인 필요
directories = "x.y" # 버전 확인 필요
```

```rust
use clap::{Args, Parser, Subcommand, ValueEnum};
use std::path::PathBuf;

#[derive(Parser)]
#[command(name = "mytool", version, about = "파일에서 패턴을 찾고 요약합니다")]
struct Cli {
    /// 설정 파일 경로
    #[arg(long, global = true, env = "MYTOOL_CONFIG")]
    config: Option<PathBuf>,
    /// 자세히 출력합니다(-vv처럼 반복 가능)
    #[arg(short, long, action = clap::ArgAction::Count, global = true)]
    verbose: u8,
    #[command(subcommand)]
    command: Command,
}

#[derive(Subcommand)]
enum Command {
    /// 패턴을 찾습니다
    Search(SearchArgs),
    /// 파일을 요약합니다
    Summary { files: Vec<PathBuf> },
}

#[derive(Args)]
struct SearchArgs {
    pattern: String,
    files: Vec<PathBuf>,
    /// 대소문자를 무시합니다
    #[arg(short, long)]
    ignore_case: bool,
    #[arg(long, value_enum)]
    format: Option<Format>,
    #[arg(long, env = "MYTOOL_MAX_COUNT")]
    max_count: Option<usize>,
}

#[derive(Clone, Copy, ValueEnum, serde::Deserialize)]
#[serde(rename_all = "lowercase")]
enum Format { Text, Json }
```

`bool` 필드는 값 없는 플래그가 되고, `ArgAction::Count`는 `-v`가 나온 횟수를 셉니다. 이 값을 실제 로그 레벨로 바꾸는 일은 6장에서 다룹니다. `ValueEnum`은 선택지를 열거형으로 제한하므로 `--format xml`처럼 잘못된 값은 파싱 단계에서 걸러집니다. `env` 속성은 옵션이 비었을 때 지정한 환경 변수를 읽으며, clap의 `env` 기능을 켜야 컴파일됩니다.

### 설정 파일 읽기와 우선순위 병합

실무 CLI는 명령줄 인자만 받지 않습니다. 매번 같은 옵션을 치기 번거로운 사용자는 설정 파일을 원하고, CI 환경은 환경 변수를 선호합니다. 흔히 쓰는 우선순위는 "명령줄 인자 > 환경 변수 > 설정 파일 > 기본값"입니다. clap의 `env`가 앞의 두 단계를 이미 합쳐 주므로, 남은 일은 설정 파일과 기본값을 그 아래에 잇는 것입니다.

핵심은 clap 쪽 필드에 `default_value`를 두지 않고 `Option`으로 받는 것입니다. 기본값이 채워져 있으면 사용자가 직접 지정한 값인지 구분할 수 없어 설정 파일 값을 덮어써 버립니다.

```rust
#[derive(serde::Deserialize, Default)]
#[serde(deny_unknown_fields)]
struct FileConfig {
    max_count: Option<usize>,
    format: Option<Format>,
}

fn load_config(path: &std::path::Path) -> anyhow::Result<FileConfig> {
    match std::fs::read_to_string(path) {
        Ok(text) => Ok(toml::from_str(&text)?),
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok(FileConfig::default()),
        Err(e) => Err(e.into()),
    }
}

// 인자(환경 변수 포함)가 있으면 그것을, 없으면 설정 파일, 그다음 기본값
let max_count = args.max_count.or(file.max_count).unwrap_or(100);
let format = args.format.or(file.format).unwrap_or(Format::Text);
```

기본 위치에 설정 파일이 없는 것은 정상이므로 빈 설정으로 넘어갑니다. 다만 사용자가 `--config`로 경로를 명시했다면 파일이 없을 때 오류로 알리는 편이 낫습니다. 파싱 실패를 어떤 메시지와 종료 코드로 보여 줄지는 3장에서 다룹니다.

### 설정 파일 위치 정하기

설정 파일 경로를 `~/.mytool.toml`처럼 하드코딩하면 운영체제마다 관례가 어긋납니다. directories 크레이트의 `ProjectDirs`는 Linux의 XDG 설정 디렉터리, macOS의 Application Support, Windows의 AppData처럼 운영체제별 위치를 찾아 줍니다(더 단순한 dirs 크레이트도 있습니다).

```rust
fn config_path(cli: &Cli) -> Option<PathBuf> {
    if let Some(p) = &cli.config {
        return Some(p.clone());
    }
    directories::ProjectDirs::from("", "", "mytool")
        .map(|d| d.config_dir().join("config.toml"))
}
```

`--config`와 환경 변수로 경로를 덮어쓸 수 있게 두면 테스트에서 실제 홈 디렉터리를 건드리지 않게 되고, 여러 설정을 오가는 사용자도 편해집니다. 셸 자동완성과 man 페이지 생성은 10장에서, 플래그와 서브커맨드를 바꿀 때의 호환성 판단은 13장에서 다룹니다.

### 흔한 실수

- 설정 파일 값을 마지막에 적용해 명령줄 인자를 덮어쓰는 순서 오류
- clap 필드에 기본값을 넣어 사용자가 지정한 값인지 구분하지 못하는 문제
- `env` 기능을 켜지 않은 채 `env` 속성을 써서 생기는 컴파일 오류
- 설정 파일 경로를 하드코딩해 운영체제 관례와 테스트 격리를 함께 깨뜨리는 실수
- `deny_unknown_fields` 없이 오타 난 설정 키를 조용히 무시하는 문제

## 3. 오류 처리(thiserror, anyhow)와 종료 코드

2장에서 읽은 설정 파일이 깨져 있거나 사용자가 없는 파일을 넘겼을 때 `mytool`이 무엇을 보여 주고 어떻게 끝나야 하는지가 이 장의 주제입니다. 핵심은 계층마다 오류를 다루는 방식이 다르다는 점입니다.

### 라이브러리 계층: thiserror로 구체 타입 만들기

`lib.rs` 쪽 코드는 호출자가 오류 종류를 보고 분기할 수 있어야 합니다. 그래서 오류를 enum으로 정의하고, thiserror로 `Display`와 `Error` 구현을 생성합니다. `#[from]`을 붙이면 원인 오류에서 변환하는 `From` 구현이 생기고, 원인은 `source()`로 이어집니다.

```rust
use std::path::PathBuf;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum MytoolError {
    #[error("잘못된 패턴입니다: {pattern}")]
    InvalidPattern { pattern: String, #[source] source: regex::Error },
    #[error("{} 파일을 읽지 못했습니다", path.display())]
    Read { path: PathBuf, #[source] source: std::io::Error },
    #[error("일치하는 줄이 없습니다")]
    NoMatch,
}
```

Go에서 `fmt.Errorf("%w")`로 감싸고 `errors.As`로 꺼내는 흐름과 비슷하지만, Rust에서는 enum이라 `match`에서 빠진 경우를 컴파일러가 잡아 줍니다.

### 애플리케이션 계층: anyhow로 맥락 쌓기

명령을 실행하는 쪽에서는 오류 타입을 일일이 나누기보다 "무엇을 하다가 실패했는지"가 중요합니다. anyhow의 `Result`는 어떤 오류든 담을 수 있고, `.with_context()`로 설명을 한 겹씩 덧붙입니다.

```rust
use anyhow::{Context, Result};

fn load_input(path: &std::path::Path) -> Result<String> {
    std::fs::read_to_string(path)
        .with_context(|| format!("{} 파일을 읽지 못했습니다", path.display()))
}
```

라이브러리는 thiserror로 매칭할 수 있는 타입을 내놓고, 애플리케이션은 anyhow로 그 타입을 감싸 맥락을 붙이는 분담이 기본입니다. 의존성은 다음과 같습니다.

```toml
[dependencies]
anyhow = "1"
thiserror = "2"
```

### main에서 메시지와 종료 코드로 바꾸기

`fn main() -> anyhow::Result<()>`도 동작하지만 오류를 Debug 형식으로 출력해 사용자 메시지로는 거칩니다. `fn main() -> ExitCode`로 두고 `run()`의 결과를 직접 해석하는 편이 낫습니다. `{:#}` 형식은 오류 사슬을 `바깥: 원인: 원인` 한 줄로 이어 줍니다.

```rust
use std::process::ExitCode;

fn main() -> ExitCode {
    match mytool::run() {
        Ok(()) => ExitCode::SUCCESS,
        Err(err) => {
            if let Some(mytool::MytoolError::NoMatch) = err.downcast_ref() {
                return ExitCode::from(1);
            }
            eprintln!("mytool: 오류: {err:#}");
            ExitCode::from(2)
        }
    }
}
```

종료 코드(exit code)는 성공 0, 실패 1이 기본이고, 사용법 오류에는 2를 많이 씁니다. clap도 인자 오류에 2로 끝냅니다. 더 세분하려면 BSD의 sysexits 관례를 따릅니다. `EX_USAGE`(64)는 사용법 오류, `EX_DATAERR`(65)는 입력 데이터 오류, `EX_NOINPUT`(66)은 입력 파일 없음을 뜻합니다. `mytool`은 grep처럼 "찾지 못함"을 1로, 실제 오류를 2로 나눠 셸 스크립트가 두 경우를 구분하게 했습니다. 위 예제처럼 `downcast_ref`로 원래 타입을 꺼내면 오류 종류별로 코드를 매핑할 수 있습니다.

### panic과 unwrap을 둘 자리

`unwrap`과 `expect`는 프로그램 버그, 곧 불변식이 깨진 경우에만 씁니다. 사용자 입력이나 파일 I/O 실패는 언제든 일어나는 일이므로 `Result`로 돌려줍니다. 테스트와 프로토타입에서는 `unwrap`을 써도 괜찮습니다. `expect` 메시지에는 "왜 여기서 실패하면 안 되는지"를 적습니다(예: `expect("정규식 리터럴은 컴파일 시점에 검증됨")`).

이 장에서 정한 종료 코드는 7장의 통합 테스트로 고정하고, 깨진 파이프를 어떻게 끝낼지는 4장에서 다룹니다.

### 흔한 실수

- 라이브러리 함수가 `anyhow::Result`를 반환해 호출자가 오류 종류를 구분하지 못합니다.
- 맥락 없이 `?`만 이어 써서 "No such file or directory"처럼 어떤 파일인지 모르는 메시지가 나옵니다.
- main에서 `{:?}`로 오류를 출력해 내부 구조가 사용자에게 그대로 보입니다.
- 도중에 `std::process::exit`를 호출해 소멸자가 실행되지 않고, 버퍼에 남은 출력이 flush되지 않습니다.
- 모든 실패를 종료 코드 1로만 끝내 스크립트가 원인을 구분하지 못합니다.

## 4. 파일과 표준 입출력 다루기

CLI 도구는 결국 바이트를 읽고 쓰는 프로그램입니다. 이 장에서는 `mytool`이 파일과 표준 입출력을 같은 방식으로 다루게 만드는 관용구를 정리합니다.

### 입력 출처를 감추는 구조

유닉스 도구는 입력 파일 자리에 `-`가 오거나 인자가 없으면 표준 입력(stdin)을 읽는 관례를 따릅니다. 경로 인자는 2장에서 본 clap 정의에서 `String`이 아니라 `PathBuf`로 받습니다. 파일과 표준 입력을 모두 `Box<dyn BufRead>`로 묶으면 처리 로직은 입력이 어디서 왔는지 알 필요가 없습니다.

```rust
use std::fs::File;
use std::io::{self, BufRead, BufReader, Write};
use std::path::Path;

pub fn open_input(path: Option<&Path>) -> io::Result<Box<dyn BufRead>> {
    match path {
        None => Ok(Box::new(io::stdin().lock())),
        Some(p) if p == Path::new("-") => Ok(Box::new(io::stdin().lock())),
        Some(p) => Ok(Box::new(BufReader::new(File::open(p)?))),
    }
}

pub fn search(input: impl BufRead, mut out: impl Write, pattern: &str) -> io::Result<()> {
    for line in input.lines() {
        let line = line?;
        if line.contains(pattern) {
            writeln!(out, "{line}")?;
        }
    }
    out.flush()
}
```

`search`는 `impl BufRead`와 `impl Write`만 받으므로 파일, 표준 입력, 메모리 버퍼 어느 쪽과도 동작합니다. 이 구조가 테스트를 얼마나 쉽게 만드는지는 7장에서 다룹니다.

### 버퍼링과 깨진 파이프

`println!`은 호출할 때마다 표준 출력(stdout)의 잠금을 얻고, 표준 출력은 줄 단위로 버퍼링되므로 줄마다 시스템 호출이 일어납니다. 출력이 많다면 `stdout().lock()`을 한 번 잡고 `BufWriter`로 감쌉니다. 끝에서는 `flush()`를 직접 호출합니다. `BufWriter`가 drop될 때도 flush는 일어나지만, 그때 생긴 오류는 조용히 버려집니다.

`mytool search foo big.log | head`처럼 받는 쪽이 먼저 끝나면 쓰기가 깨진 파이프(EPIPE)로 실패합니다. Rust 프로그램은 SIGPIPE를 무시하도록 시작하므로 프로세스가 신호로 죽지 않습니다. 대신 `println!`은 panic하고, `write!`는 `ErrorKind::BrokenPipe` 오류를 돌려줍니다. 사용자 입장에서는 정상 상황이므로 오류 메시지 없이 끝내는 편이 맞습니다.

```rust
use std::io::{self, BufWriter};
use std::process::ExitCode;

fn main() -> ExitCode {
    let out = BufWriter::new(io::stdout().lock());
    match mytool::run(out) {
        Ok(()) => ExitCode::SUCCESS,
        Err(e) if e.kind() == io::ErrorKind::BrokenPipe => ExitCode::SUCCESS,
        Err(e) => {
            eprintln!("mytool: {e}");
            ExitCode::FAILURE
        }
    }
}
```

anyhow를 쓴다면 `downcast_ref::<io::Error>()`로 같은 판별을 합니다. 어떤 종료 코드로 끝낼지의 일반 원칙은 3장을 따릅니다.

### 경로와 UTF-8이 아닌 파일명

운영체제의 파일명은 UTF-8이라는 보장이 없습니다. 그래서 Rust는 경로를 `String`이 아닌 `Path`/`PathBuf`로, 그 바탕을 `OsStr`/`OsString`으로 다룹니다. 경로는 끝까지 `Path`로 들고 다니고, 사람에게 보여 줄 때만 `path.display()`를 씁니다. `to_string_lossy()`는 깨진 바이트를 대체 문자로 바꾸므로 출력용으로만 쓰고, 그 결과로 다시 파일을 열면 안 됩니다.

### 원자적 쓰기와 터미널 감지

결과 파일을 직접 덮어쓰다 중간에 실패하면 반쯤 쓰인 파일이 남습니다. 같은 디렉터리에 임시 파일을 쓰고 rename하면 읽는 쪽은 이전 파일이나 완성된 파일만 봅니다. rename은 같은 파일 시스템 안에서만 원자적이고, 다른 파일 시스템 사이에서는 실패하므로 임시 파일은 대상과 같은 디렉터리에 만듭니다.

```rust
use std::io::{self, Write};
use std::path::Path;
use tempfile::NamedTempFile;

pub fn write_atomic(dest: &Path, data: &[u8]) -> io::Result<()> {
    let dir = dest.parent().filter(|p| !p.as_os_str().is_empty()).unwrap_or(Path::new("."));
    let mut tmp = NamedTempFile::new_in(dir)?;
    tmp.write_all(data)?;
    tmp.as_file().sync_all()?;
    tmp.persist(dest).map_err(|e| e.error)?;
    Ok(())
}
```

마지막으로 `std::io::IsTerminal` 트레이트의 `io::stdout().is_terminal()`로 표준 출력이 터미널인지 알 수 있습니다. 파이프로 넘길 때는 정렬용 공백이나 머리글을 빼고 한 줄에 한 결과만 내는 식으로 형식을 바꿉니다. 이 결과로 색상과 진행 표시를 켜고 끄는 세부는 8장에서 다룹니다.

### 흔한 실수

- 반복문 안에서 `println!`을 써서 버퍼 없이 출력하는 실수
- 마지막 `flush()`를 빠뜨려 쓰기 오류를 놓치는 실수
- 깨진 파이프에서 panic하거나 오류 메시지를 출력하는 실수
- 경로를 `String`으로 바꿔 다루다 UTF-8이 아닌 파일명을 잃는 실수
- `/tmp`처럼 다른 디렉터리에 임시 파일을 만든 뒤 rename하는 실수

## 5. 비동기와 병렬 처리(tokio, rayon)

`mytool`이 파일 수백 개를 훑거나 원격 자원을 여러 개 받아 와야 한다면 일을 동시에 처리해야 합니다. 이때 먼저 정할 것은 어떤 일을 어떤 도구로 처리하느냐입니다.

### 판단 기준: CPU 바운드와 I/O 바운드

많은 파일에서 패턴을 찾고 요약하는 일은 계산이 대부분인 CPU 바운드 작업입니다. 이런 작업에는 스레드 풀 위에서 데이터를 나눠 처리하는 rayon이 맞습니다. 반대로 네트워크 요청처럼 기다리는 시간이 대부분인 I/O 바운드 작업에는 tokio 같은 비동기 런타임이 맞습니다. 대부분의 CLI는 둘 중 하나만 있으면 충분합니다. 로컬 파일 몇 개를 읽는 도구에 tokio를 들이면 의존성과 컴파일 시간만 늘어나는 경우가 많습니다. Go는 goroutine 하나로 두 경우를 모두 처리하고, Python은 asyncio와 multiprocessing을 나눠 쓰는데, Rust는 Python 쪽에 가깝게 용도별로 도구를 고릅니다.

rayon은 순차 `iter()`를 `par_iter()`로 바꾸는 최소한의 변경으로 시작합니다. `collect`는 입력 순서를 지켜 결과를 모으므로, 출력은 병렬 처리가 끝난 뒤 순서대로 한 번에 씁니다.

```rust
use rayon::prelude::*;
use std::path::PathBuf;

fn count_matches(paths: &[PathBuf], pattern: &str, jobs: usize) -> anyhow::Result<Vec<(PathBuf, usize)>> {
    rayon::ThreadPoolBuilder::new().num_threads(jobs).build_global()?;
    paths
        .par_iter()
        .map(|p| {
            let text = std::fs::read_to_string(p)?;
            Ok((p.clone(), text.matches(pattern).count()))
        })
        .collect()
}
```

스레드 수는 `RAYON_NUM_THREADS` 환경 변수로도 바꿀 수 있지만, 위처럼 `--jobs` 플래그 값을 `ThreadPoolBuilder`에 넘기는 편이 사용자에게 더 잘 보입니다. 플래그 정의는 2장에서 다룹니다.

### tokio 런타임과 동시성 제한

`#[tokio::main]`은 기본으로 멀티 스레드 런타임을 띄웁니다. 요청 몇 개를 기다리기만 하는 CLI라면 `#[tokio::main(flavor = "current_thread")]`로 스레드 하나만 쓰는 편이 시작 비용이 적고 동작도 예측하기 쉽습니다. `Cargo.toml`에서는 필요한 feature만 켭니다.

```toml
[dependencies]
tokio = { version = "1", features = ["rt", "macros", "sync", "signal"] }
```

작업을 한꺼번에 `spawn`하면 원격 서버나 파일 디스크립터 한도를 넘기기 쉽습니다. `Semaphore`로 동시에 실행되는 작업 수를 제한합니다.

```rust
use std::sync::Arc;
use tokio::sync::Semaphore;

async fn fetch_all(urls: Vec<String>, limit: usize) -> anyhow::Result<()> {
    let sem = Arc::new(Semaphore::new(limit));
    let mut handles = Vec::new();
    for url in urls {
        let permit = sem.clone().acquire_owned().await?;
        handles.push(tokio::spawn(async move {
            let _permit = permit; // 작업이 끝나면 허가를 반납합니다
            fetch(&url).await
        }));
    }
    for h in handles {
        h.await??;
    }
    Ok(())
}
```

스트림을 쓴다면 `buffer_unordered(limit)`로 같은 효과를 냅니다.

### Ctrl-C 처리와 취소

사용자가 Ctrl-C를 누르면 진행 중인 작업을 멈추고 임시 파일 같은 흔적을 정리한 뒤 끝내야 합니다. tokio에서는 `tokio::signal::ctrl_c`와 `select!`로 본 작업과 신호를 경쟁시킵니다. 여러 작업에 취소를 알릴 때는 취소 토큰 하나를 공유해 각 작업이 확인하게 합니다. 동기 코드라면 ctrlc 계열 크레이트로 플래그를 세우고 루프에서 확인합니다. 유닉스 관례상 인터럽트로 끝날 때는 종료 코드 130을 쓰며, 종료 코드 설계 자체는 3장에서 다룹니다.

```rust
tokio::select! {
    res = run_jobs() => res?,
    _ = tokio::signal::ctrl_c() => {
        cleanup_temp_files();
        return Ok(std::process::ExitCode::from(130));
    }
}
```

두 세계를 섞어야 할 때는 블로킹 I/O나 무거운 계산을 `tokio::task::spawn_blocking`으로 격리합니다. rayon 작업을 비동기 코드에서 기다려야 한다면 `rayon::spawn` 안에서 계산하고 결과를 `oneshot` 채널로 넘깁니다. 비동기 컨텍스트 안에서 `block_on`을 다시 호출하면 런타임이 패닉하므로 피합니다. 병렬 작업에 진행 표시줄을 붙이는 방법은 8장에서, 병렬화 효과를 측정하는 방법은 11장에서 다룹니다.

### 흔한 실수

- async 함수 안에서 `std::fs`나 무거운 계산을 그대로 실행해 런타임 스레드를 막는 실수
- 제한 없이 `spawn`해 연결 수나 메모리가 폭증하는 실수
- 런타임 안에서 새 런타임을 만들거나 `block_on`을 중첩하는 실수
- 병렬 작업 안에서 바로 출력해 결과 줄의 순서가 섞이는 실수
- 필요하지 않은데 tokio를 들여 컴파일 시간만 늘리는 실수

## 6. 로깅과 진단

`mytool`이 커지면 "지금 무엇을 하고 있는지"를 알려 줄 통로가 필요합니다. 이 장은 그 통로를 사용자 결과와 섞이지 않게 여는 방법을 다룹니다.

### 결과는 표준 출력, 진단은 표준 오류

원칙은 하나입니다. 사용자가 요청한 결과는 표준 출력으로, 로그와 진단은 표준 오류로 보냅니다. `mytool search foo *.log | sort`처럼 결과를 파이프로 넘길 때 로그가 표준 출력에 섞이면 다음 프로그램이 로그 줄까지 데이터로 읽습니다. 로그와 오류 메시지도 구분합니다. 3장에서 만든 오류 메시지는 로그를 켜지 않은 사용자도 읽고 이해할 수 있어야 하며, 로그는 원인을 더 깊이 파고들 때 쓰는 보조 수단입니다.

### tracing 설정과 `-v`/`-q` 매핑

Rust에는 두 가지 흔한 선택지가 있습니다. log와 env_logger 조합은 가볍고 설정이 거의 없습니다. tracing은 span으로 단계를 묶고 필드를 구조화해 남길 수 있으며, 5장의 tokio처럼 비동기 코드에서도 맥락이 끊기지 않습니다. 단계 추적이 필요하면 tracing을, 메시지 몇 줄이면 충분하면 log를 고릅니다.

```toml
[dependencies]
tracing = "0.1"
tracing-subscriber = { version = "0.3", features = ["env-filter"] }
```

2장에서 `ArgAction::Count`로 정의한 `-v`/`-q` 횟수를 레벨로 바꾸고, 구독자를 표준 오류에 연결합니다.

```rust
use tracing_subscriber::EnvFilter;

fn level_from_flags(verbose: u8, quiet: u8) -> &'static str {
    match verbose as i16 - quiet as i16 {
        i16::MIN..=-2 => "off",
        -1 => "error",
        0 => "warn",
        1 => "info",
        2 => "debug",
        _ => "trace",
    }
}

pub fn init_logging(verbose: u8, quiet: u8) {
    // RUST_LOG가 있으면 그것을 우선하고, 없으면 플래그를 따릅니다.
    let filter = match std::env::var("RUST_LOG") {
        Ok(s) if !s.is_empty() => EnvFilter::new(s),
        _ => EnvFilter::new(level_from_flags(verbose, quiet)),
    };
    tracing_subscriber::fmt()
        .with_env_filter(filter)
        .with_writer(std::io::stderr)
        .init();
}
```

기본 레벨은 warn으로 둡니다. 아무 플래그 없이 실행해도 경고는 보이고, info 이하는 `-v`를 준 사람만 봅니다. RUST_LOG와 플래그가 함께 주어졌을 때 무엇을 우선할지는 정답이 없습니다. 위 예제는 RUST_LOG를 우선했지만, 어느 쪽이든 하나로 정하고 도움말에 적어 둡니다. `init_logging`은 `main`에서 인자를 파싱한 직후 한 번만 호출합니다.

### span으로 단계 추적하기

`mytool`의 일은 파일 읽기, 패턴 검색, 요약의 세 단계입니다. 각 단계를 span으로 감싸면 로그 줄마다 어느 단계, 어느 파일에서 나온 것인지가 붙습니다.

```rust
use std::path::Path;
use tracing::{debug, info_span, instrument};

#[instrument(skip(text), fields(bytes = text.len()))]
fn search(pattern: &str, text: &str) -> usize {
    let n = text.matches(pattern).count();
    debug!(matches = n, "검색 완료");
    n
}

fn process(path: &Path, pattern: &str) -> std::io::Result<usize> {
    let _span = info_span!("file", path = %path.display()).entered();
    let text = std::fs::read_to_string(path)?;
    Ok(search(pattern, &text))
}
```

`matches = n`처럼 값을 필드로 남기면 문자열 안에 섞어 넣을 때보다 걸러 보기 쉽습니다. span을 시간 측정과 프로파일링에 쓰는 방법은 11장에서 다룹니다.

### 버그 리포트용 진단 정보

사용자가 버그를 알릴 때 붙일 정보를 한 번에 출력하는 명령을 둡니다. `mytool --version --verbose`나 `mytool doctor` 같은 서브커맨드가 흔한 형태입니다. 버전(`env!("CARGO_PKG_VERSION")`), 빌드 타깃과 운영체제(`std::env::consts::OS`, `ARCH`), 읽은 설정 파일 경로, 최종 적용된 설정 값, 켜진 기능을 담습니다. 토큰 같은 비밀 값은 이 출력에서 반드시 빼야 하며, 자세한 처리는 12장에서 다룹니다. 이 정보를 이슈 템플릿과 연결하는 운영 흐름은 13장에서 다룹니다.

### 흔한 실수

- 디버그용 `println!`을 지우지 않아 표준 출력 결과가 오염되는 실수
- 로거의 출력 대상을 지정하지 않거나 표준 출력으로 잡아 파이프가 깨지는 실수
- 로거 초기화를 빠뜨려 `debug!`, `info!`가 아무 출력 없이 사라지는 경우
- `-q`를 줬는데 기본 레벨 계산을 잘못해 경고가 계속 나오는 매핑 실수
- 요청 헤더나 설정 구조체를 통째로 로그에 남겨 비밀 값이 노출되는 실수

## 7. 테스트(단위, 통합, 스냅샷)

CLI 테스트는 바이너리를 실행해 출력을 비교하는 일부터 떠올리기 쉽지만, 대부분의 동작은 그보다 훨씬 가벼운 단위 테스트로 검증할 수 있습니다. 이 장은 테스트하기 쉬운 구조를 먼저 세우고, 그 위에 단위 테스트, 통합 테스트, 스냅샷 테스트를 차례로 쌓습니다.

### 테스트하기 쉬운 구조와 단위 테스트

1장에서 main.rs를 얇게 두고 로직을 lib.rs로 옮긴 이유가 여기서 드러납니다. 4장에서 처리 함수가 `impl BufRead`와 `impl Write`를 받게 했으므로, 테스트에서는 바이트 슬라이스를 입력으로 넣고 `Vec<u8>`에 출력을 받아 확인하면 됩니다. 실제 파일도 터미널도 필요 없습니다. 환경 변수나 현재 디렉터리 같은 전역 상태도 함수 안에서 직접 읽지 말고 인자로 넘기는 편이 낫습니다. 전역 상태를 읽는 코드는 테스트끼리 서로 영향을 주기 때문입니다.

단위 테스트는 같은 파일 안의 `#[cfg(test)] mod tests`에 둡니다. `use super::*`로 부모 모듈을 가져오므로 비공개 함수도 테스트할 수 있고, `cargo test`가 이를 실행합니다.

```rust
use std::io::{BufRead, Write};

pub fn count_matches(input: impl BufRead, mut out: impl Write, pat: &str) -> std::io::Result<usize> {
    let mut n = 0;
    for line in input.lines() {
        let line = line?;
        if line.contains(pat) {
            writeln!(out, "{line}")?;
            n += 1;
        }
    }
    Ok(n)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn prints_only_matching_lines() {
        let input = b"apple\nbanana\napricot\n";
        let mut out = Vec::new();
        let n = count_matches(&input[..], &mut out, "ap").unwrap();
        assert_eq!(n, 2);
        assert_eq!(String::from_utf8(out).unwrap(), "apple\napricot\n");
    }
}
```

### 통합 테스트와 assert_cmd

`tests/` 아래의 각 파일은 별도 크레이트로 컴파일되며 라이브러리의 공개 API만 볼 수 있습니다. 여러 파일이 함께 쓰는 도우미는 `tests/common/mod.rs`에 둡니다. 바이너리만 있는 크레이트는 통합 테스트에서 함수를 import할 수 없으므로, lib.rs 분리는 여기서도 필요합니다.

명령줄 동작 전체는 assert_cmd로 확인합니다. `Command::cargo_bin("mytool")`이 빌드된 바이너리를 찾아 실행하고, `.arg()`와 `.write_stdin()`으로 입력을 넣은 뒤 `.assert()`로 결과를 검증합니다. `.success()`, `.failure()`, `.code(n)`로 종료 코드를 확인하고, `.stdout()`과 `.stderr()`에는 predicates 크레이트의 조건을 넘깁니다. `str::contains`, `str::is_match`(정규식), `path::exists` 같은 조건은 `and`, `not`으로 조합할 수 있습니다. 3장에서 정한 종료 코드 약속과 6장의 "로그는 표준 오류로" 원칙을 이 테스트가 고정합니다.

파일 시스템을 건드리는 테스트는 `tempfile::tempdir()`로 만든 임시 디렉터리에서 돌립니다. 이 디렉터리는 drop될 때 지워지므로 병렬 실행이나 재실행에서도 서로 간섭하지 않습니다. assert_fs의 `TempDir`을 쓰면 `child()`, `write_str()`, `assert(predicate)`로 파일 준비와 검증을 더 짧게 쓸 수 있습니다. 2장에서 다룬 설정 파일 위치나 환경 변수는 `.env()`와 `.current_dir()`로 테스트 안에서 통제합니다.

```toml
[dev-dependencies]
assert_cmd = "x.y" # 버전 확인 필요
predicates = "x.y" # 버전 확인 필요
tempfile = "3"
insta = "x.y" # 버전 확인 필요
```

```rust
use assert_cmd::Command;
use predicates::prelude::*;
use std::fs;

#[test]
fn search_reports_match_and_missing_file() {
    let dir = tempfile::tempdir().unwrap();
    let file = dir.path().join("notes.txt");
    fs::write(&file, "todo: write tests\ndone\n").unwrap();

    Command::cargo_bin("mytool").unwrap()
        .args(["search", "todo"])
        .arg(&file)
        .env("NO_COLOR", "1")
        .assert()
        .success()
        .stdout(predicate::str::contains("write tests"));

    Command::cargo_bin("mytool").unwrap()
        .args(["search", "todo", "no-such-file.txt"])
        .current_dir(dir.path())
        .assert()
        .failure()
        .stderr(predicate::str::contains("no-such-file.txt"));
}
```

### insta 스냅샷 테스트

요약 보고서처럼 출력이 길거나 형식이 자주 바뀌면 기대값을 코드에 적어 두기 어렵습니다. insta는 `assert_snapshot!`(문자열)이나 `assert_debug_snapshot!`(Debug 형식)으로 처음 실행한 결과를 `.snap` 파일에 저장하고, 이후 실행에서 달라지면 테스트를 실패시킵니다. 달라진 결과는 `cargo insta review`로 하나씩 비교해 승인하거나 거부하고, 의도한 변경이 확실할 때만 `cargo insta accept`로 일괄 승인합니다. `.snap` 파일은 저장소에 커밋해 리뷰어가 출력 변화를 diff로 보게 합니다. 임시 경로나 시각처럼 실행마다 바뀌는 값은 redaction이나 필터로 고정해야 스냅샷이 흔들리지 않습니다. assert_cmd 출력을 그대로 스냅샷으로 남기는 도우미 크레이트도 있으니 필요하면 검토합니다.

CI에서 이 테스트들을 여러 플랫폼으로 돌리는 구성은 10장과 13장에서 다룹니다.

### 흔한 실수

- 로직을 main.rs에만 두어 통합 테스트에서 함수를 import하지 못하는 경우
- 테스트가 실제 홈 디렉터리나 고정 경로를 읽고 써서 개발자 환경을 더럽히는 경우
- 색상이나 터미널 감지 때문에 출력이 달라지는 경우. `NO_COLOR`나 `--color=never`로 고정하며, 세부 관례는 8장에서 다룹니다.
- 스냅샷 변경을 검토 없이 일괄 승인해 회귀를 기대값으로 굳히는 실수
- 테스트 순서나 `std::env::set_var` 같은 전역 환경 변수 변경에 의존해 병렬 실행에서 간헐적으로 실패하는 경우

## 8. 터미널 UI와 색상, 진행 표시

색상, 진행 표시, 대화형 프롬프트는 사람이 터미널 앞에 있을 때만 의미가 있습니다. 그래서 이 장의 중심은 기능을 화려하게 만드는 법보다 각 요소를 언제 켜고 끌지 정하는 판단입니다.

### 색상 출력과 `--color` 관례

색상 크레이트는 역할이 조금씩 다릅니다. anstream은 clap과 같은 계열로, 출력 스트림이 상황에 맞춰 ANSI 이스케이프를 알아서 걸러 줍니다. owo-colors는 문자열에 색을 입히는 데만 집중한 가벼운 크레이트이고, console은 색상과 터미널 유틸리티를 묶어 제공합니다.

어떤 크레이트를 쓰든 색상 사용 여부는 프로그램 시작 시 한곳에서 한 번 결정하고 출력 계층에 넘깁니다. 우선순위는 명시적 `--color=always|never`가 가장 높고, 그다음이 NO_COLOR 환경 변수, 마지막이 `auto`일 때의 터미널 감지입니다. CLICOLOR_FORCE 같은 다른 관례 변수도 있지만 지원 범위는 도구마다 다릅니다. 플래그는 2장에서 본 ValueEnum으로 정의하면 됩니다.

```rust
use clap::ValueEnum;
use std::io::IsTerminal;

#[derive(Clone, Copy, ValueEnum)]
pub enum ColorChoice { Auto, Always, Never }

pub fn use_color(choice: ColorChoice, is_tty: bool) -> bool {
    match choice {
        ColorChoice::Always => true,
        ColorChoice::Never => false,
        ColorChoice::Auto => {
            let no_color = std::env::var_os("NO_COLOR").is_some_and(|v| !v.is_empty());
            !no_color && is_tty
        }
    }
}

// 표준 출력과 표준 오류는 따로 판단합니다.
// let out_color = use_color(choice, std::io::stdout().is_terminal());
// let err_color = use_color(choice, std::io::stderr().is_terminal());
```

`mytool search ... | less`처럼 표준 출력은 파이프여도 표준 오류는 여전히 터미널일 수 있습니다. 두 스트림을 따로 판단해야 하는 이유입니다. 3장에서 만든 오류 메시지에도 `err_color` 결과를 그대로 씁니다.

### indicatif 진행 표시줄과 스피너

진행 표시는 결과가 아니므로 표준 오류에 그립니다. 표준 출력에 그리면 파이프로 넘긴 결과에 제어 문자가 섞입니다. 표준 오류가 터미널이 아니면 아예 숨깁니다.

```rust
use indicatif::{ProgressBar, ProgressDrawTarget, ProgressStyle};
use std::io::IsTerminal;

pub fn file_progress(len: u64) -> ProgressBar {
    let pb = ProgressBar::new(len);
    pb.set_draw_target(if std::io::stderr().is_terminal() {
        ProgressDrawTarget::stderr()
    } else {
        ProgressDrawTarget::hidden()
    });
    pb.set_style(
        ProgressStyle::with_template("{spinner} {bar:30} {pos}/{len} {msg}")
            .expect("템플릿은 고정 문자열이므로 항상 유효합니다"),
    );
    pb
}
```

파일을 하나 처리할 때마다 `pb.inc(1)`을 부르고, 끝나면 `finish_and_clear()`로 지웁니다. `ProgressBar`는 복제해 여러 스레드에서 공유할 수 있으므로 5장의 rayon 작업 안에서도 그대로 씁니다. 진행 중에 메시지를 찍을 때는 `eprintln!` 대신 `pb.println()`이나 `pb.suspend()`를 써야 표시줄이 깨지지 않습니다. 6장의 로그를 함께 쓴다면 로그 출력도 `suspend` 안에서 처리합니다.

### 대화형 프롬프트와 전체 화면 TUI

dialoguer의 `Confirm`, `Input`, `Select`로 확인이나 선택을 받을 수 있습니다. 다만 CI나 파이프에서는 응답할 사람이 없습니다. 표준 입력이 터미널이 아니면 프롬프트를 띄우지 말고, `--yes`가 있으면 기본값으로 진행하고 없으면 "`--yes`로 확인을 건너뛸 수 있습니다" 같은 메시지와 함께 오류로 끝냅니다.

ratatui 같은 전체 화면 TUI는 실시간 갱신과 키 입력이 도구의 본질일 때만 고릅니다. 시스템 모니터나 대화형 탐색기가 그런 예입니다. 대가도 큽니다. 종료나 panic 때 터미널 상태를 복구해야 하고, 테스트가 어렵고, 출력을 파이프로 넘길 수 없습니다. `mytool`처럼 결과를 줄 단위로 내보내는 도구라면 줄 단위 출력으로 충분합니다. 자식 프로세스에 색상과 터미널 설정을 어떻게 물려줄지는 9장에서 다룹니다.

### 흔한 실수

- 진행 표시줄을 표준 출력에 그려 파이프 결과를 오염시키는 실수
- NO_COLOR를 무시하고 항상 색을 입히는 실수
- 표준 출력만 보고 판단해 파일로 리다이렉션한 결과에 ANSI 이스케이프가 섞이는 실수
- 비대화형 환경을 고려하지 않아 CI가 프롬프트 앞에서 멈추는 실수
- panic 시 TUI의 터미널 상태(원시 모드, 대체 화면)를 복구하지 않는 실수

## 9. 외부 프로세스 호출과 서명된 업데이트

`mytool`이 `git` 같은 외부 프로그램을 부르거나 새 버전으로 스스로 바뀔 때는 작은 습관 하나가 보안 사고로 이어집니다. 이 장은 두 작업을 안전하게 처리하는 관용구를 정리합니다.

### 셸을 거치지 않는 Command

`std::process::Command`는 프로그램을 직접 실행하고 인자를 하나씩 넘깁니다. 셸이 끼지 않으므로 사용자가 넘긴 패턴에 `;`나 `$(...)`가 들어 있어도 한 인자로 그대로 전달됩니다. 명령 주입은 `sh -c`에 문자열을 끼워 넣을 때 생깁니다. Python에서 `shell=True`를 피하라는 조언과 같은 이야기입니다.

```rust
use anyhow::{bail, Context, Result};
use std::process::Command;

fn git_grep(pattern: &str) -> Result<String> {
    let git = which::which("git").context("git을 PATH에서 찾을 수 없습니다")?;
    let out = Command::new(git)
        .args(["grep", "-n", "--", pattern])
        .output()
        .context("git을 실행하지 못했습니다")?;
    match out.status.code() {
        Some(0) | Some(1) => Ok(String::from_utf8_lossy(&out.stdout).into_owned()),
        Some(c) => bail!("git이 종료 코드 {c}로 실패했습니다"),
        None => bail!("git이 시그널로 종료되었습니다"),
    }
}
```

`--`는 `-`로 시작하는 패턴이 옵션으로 해석되지 않게 막습니다.

### 출력, 종료 상태, 타임아웃

`output()`은 출력을 끝까지 메모리에 모읍니다. 출력이 길거나 바로 보여 줘야 하면 `spawn()`과 `Stdio::piped()`로 자식의 표준 출력을 `BufReader`로 감싸 줄 단위로 읽습니다. 이때 표준 출력과 표준 오류를 둘 다 piped로 두고 한쪽만 읽으면, 자식이 다른 쪽 파이프 버퍼를 채운 채 멈춰 교착이 생깁니다. 읽지 않을 쪽은 `Stdio::inherit()`나 `Stdio::null()`로 두거나 별도 스레드에서 읽습니다.

종료 상태는 `status.success()`로 확인하고, 세부 구분이 필요하면 `code()`를 봅니다. Unix에서 자식이 시그널로 끝나면 `code()`는 `None`입니다. 실패를 오류로 바꾸는 방식은 3장을 따릅니다.

표준 라이브러리에는 대기 시간 제한이 없습니다. `try_wait()`로 주기적으로 확인하다 기한이 지나면 `kill()`을 부르거나, 이를 감싼 크레이트를 씁니다. 이미 tokio를 쓴다면 `tokio::process::Command`와 `tokio::time::timeout`을 조합합니다. `which` 크레이트로 실행 파일을 미리 찾아 두면 모호한 OS 오류 대신 무엇을 설치해야 하는지 알려 줄 수 있고, Windows의 `.exe` 확장자 차이도 이 크레이트가 처리합니다.

### 자체 업데이트의 단계

`mytool self-update`는 다음 순서로 진행합니다.

1. 릴리스 메타데이터에서 최신 버전과 아티팩트 URL 조회
2. 현재 버전과 SemVer로 비교해 더 새로울 때만 진행
3. 실행 파일과 같은 디렉터리의 임시 파일로 다운로드
4. 체크섬과 서명 검증
5. rename으로 원자적 교체, 기존 바이너리는 백업
6. 교체 후 실패하면 백업으로 롤백

교체는 4장의 임시 파일 후 rename 관용구를 바이너리에 적용한 것입니다. Windows는 실행 중인 파일을 덮어쓸 수 없으므로 기존 파일 이름을 먼저 바꾸고 새 파일을 그 자리에 놓습니다.

체크섬만으로는 부족합니다. 체크섬 파일도 같은 서버에서 받으므로, 서버가 침해되면 공격자는 둘 다 바꿀 수 있습니다. 체크섬은 전송 중 손상만 잡고 출처는 보장하지 않습니다. 그래서 minisign이나 ed25519 공개 키를 바이너리에 내장하고 서명을 검증합니다.

```rust
use ed25519_dalek::{Signature, VerifyingKey};

const PUBLIC_KEY: [u8; 32] = *include_bytes!("../keys/release.pub");

fn verify(artifact: &[u8], sig: &[u8; 64]) -> anyhow::Result<()> {
    let key = VerifyingKey::from_bytes(&PUBLIC_KEY)?;
    key.verify_strict(artifact, &Signature::from_bytes(sig))
        .map_err(|_| anyhow::anyhow!("서명이 일치하지 않아 업데이트를 중단합니다"))
}
```

Homebrew, 배포판 저장소, `cargo install`로 설치된 바이너리를 스스로 바꾸면 패키지 관리자의 기록과 실제 파일이 어긋납니다. 이런 빌드에서는 기능 플래그로 자체 업데이트를 빼고 `brew upgrade mytool` 같은 명령을 안내합니다. 아티팩트와 서명 파일을 만들어 올리는 쪽은 10장, 공급망 보안 일반은 12장에서 다룹니다.

### 흔한 실수

- `format!`으로 만든 문자열을 `sh -c`에 넘기는 방식
- 종료 상태를 확인하지 않고 출력만 사용
- 체크섬만 검증하고 서명은 생략
- `/tmp`에 받은 파일을 다른 파일 시스템의 실행 파일 위치로 rename
- 패키지 관리자 설치본을 자체 업데이트로 덮어쓰기

## 10. 빌드와 크로스 컴파일과 배포

이제 완성한 `mytool`을 빌드해서 사용자에게 전달할 차례입니다. 이 장에서는 빌드 설정, 여러 플랫폼용 빌드, 배포 채널을 차례로 정합니다.

### release 프로필이 맞바꾸는 것

`cargo build --release`의 기본값만으로도 쓸 만한 바이너리가 나옵니다. 설정을 조정할지는 각 항목이 무엇을 내주고 무엇을 얻는지 보고 판단합니다.

```toml
[profile.release]
lto = true          # 크레이트 경계를 넘는 최적화, 링크가 느려짐
codegen-units = 1   # 최적화 여지는 늘고 병렬 컴파일은 줄어듦
strip = true        # 심볼 제거로 크기 감소, 크래시 분석이 어려워짐
panic = "abort"     # 되감기 코드 제거, 크기 감소
```

`lto`와 `codegen-units`는 빌드 시간을 대가로 실행 속도와 크기를 얻습니다. 로컬에서 자주 빌드하는 개발 흐름에는 부담이 크므로, 이런 설정은 배포용 빌드에서만 켜는 편이 낫습니다. `strip`은 배포물을 줄이는 대신 사용자 환경에서 난 크래시의 스택 추적을 읽기 어렵게 만듭니다. `panic = "abort"`를 쓰면 panic이 나는 즉시 프로세스가 끝나고 소멸자도 돌지 않습니다. 3장에서 정한 대로 panic을 버그에만 쓰고 있어야 안심하고 켤 수 있습니다. 크기 분석과 효과 측정은 11장에서 다룹니다.

### 타깃 트리플과 크로스 컴파일

Rust는 빌드 대상을 `x86_64-unknown-linux-musl`, `aarch64-apple-darwin` 같은 타깃 트리플로 부릅니다. 아키텍처, 벤더, OS, ABI 순서입니다. `rustup target add`는 해당 타깃의 표준 라이브러리만 내려받습니다. 그 타깃용 링커와 C 라이브러리는 따로 갖춰야 하므로, 이 명령만으로 크로스 컴파일이 끝나는 경우는 드뭅니다. C 코드를 빌드하는 의존성이 하나라도 있으면 문제가 바로 드러납니다.

이 빈자리를 메우는 도구가 두 가지입니다. cross는 타깃별 툴체인이 갖춰진 컨테이너 안에서 빌드하므로 설정이 거의 필요 없지만, 컨테이너 실행 환경이 있어야 합니다. cargo-zigbuild는 zig를 링커로 써서 컨테이너 없이 링크하고, 링크할 glibc 버전을 지정할 수 있습니다. 리눅스용으로는 musl 타깃으로 정적 링크하는 방법도 자주 씁니다. glibc 버전에 묶이지 않아 구형 배포판에서도 단일 바이너리 그대로 실행되기 때문입니다. 대신 musl의 기본 할당자가 느릴 수 있으므로 11장의 측정을 거쳐 판단합니다.

```bash
rustup target add x86_64-unknown-linux-musl
cargo build --release --target x86_64-unknown-linux-musl
cargo zigbuild --release --target aarch64-unknown-linux-gnu
```

### 매트릭스 빌드와 배포 채널

GitHub Actions에서는 OS와 타깃 조합을 매트릭스로 나열하고, 태그를 푸시하면 각 조합의 아카이브를 릴리스에 올리는 구성이 일반적입니다. macOS와 Windows 바이너리는 서명과 링커 문제 때문에 해당 OS 러너에서 빌드하는 편이 안전합니다. 이 작업을 직접 짜는 대신 cargo-dist 같은 도구에 맡기면 워크플로 파일, 아티팩트, 설치 스크립트, Homebrew 포뮬러까지 한 번에 만들어 줍니다. 이런 도구는 1장에서 채운 `Cargo.toml` 메타데이터를 그대로 읽으므로, 설명과 저장소 주소를 미리 정확히 적어 두어야 합니다.

배포 채널마다 성격이 다릅니다.

- crates.io와 `cargo install`: Rust 툴체인이 있는 사용자가 소스에서 빌드합니다. 게시는 쉽지만 일반 사용자에게는 진입 장벽입니다.
- Homebrew와 배포판 패키지 저장소: 설치와 업데이트를 패키지 관리자에 맡깁니다. 저장소 관리자의 검토를 거쳐야 할 수 있습니다.
- 바이너리 직접 다운로드: 아카이브와 함께 체크섬과 서명 파일을 게시합니다. 그 검증은 9장에서 다룬 클라이언트 쪽이 맡습니다.

처음에는 crates.io와 바이너리 다운로드로 시작하고, 사용자가 늘면 Homebrew 같은 채널을 더하는 순서가 무난합니다. 채널을 늘릴수록 릴리스마다 갱신할 곳도 늘어나기 때문입니다.

셸 자동완성과 man 페이지는 2장에서 정의한 clap 구조에서 그대로 생성해 아카이브에 함께 넣습니다. `build.rs`에서 만드는 방법도 있지만, 숨은 서브커맨드로 두면 빌드 스크립트가 단순해지고 바이너리와 버전이 어긋나지 않습니다.

```rust
use clap::CommandFactory;
use clap_complete::{generate, Shell};

fn gen_assets(shell: Shell) -> std::io::Result<()> {
    let mut cmd = Cli::command();
    generate(shell, &mut cmd, "mytool", &mut std::io::stdout());
    clap_mangen::Man::new(Cli::command()).render(&mut std::io::stdout())
}
```

### 흔한 실수

- 최신 glibc 환경에서 빌드해 구형 배포판에서 실행이 실패합니다.
- `strip`만 켜고 디버그 심볼을 따로 보관하지 않아 크래시를 분석할 수 없습니다.
- 아티팩트 이름에 타깃 트리플을 넣지 않아 사용자가 맞는 파일을 고르지 못합니다.
- 자동완성 파일을 바이너리와 따로 관리해 플래그가 어긋납니다.
- 체크섬 파일 없이 바이너리만 올려 사용자가 무결성을 확인할 방법이 없습니다.

버전 정책과 릴리스 운영 자동화는 13장에서 이어 갑니다.

## 11. 성능 측정과 최적화

느리다는 느낌만으로 코드를 고치면 엉뚱한 곳을 다듬기 쉽습니다. 이 장은 먼저 측정하고, 측정 결과가 가리키는 곳만 고친다는 원칙을 따릅니다. 비교는 언제나 같은 입력, 같은 기계, 같은 빌드 조건에서 하고, 디버그 빌드가 아니라 `cargo build --release`로 만든 바이너리로 측정합니다. release 프로필의 세부 설정은 10장에서 다룹니다.

### 측정 도구 고르기

무엇을 알고 싶은지에 따라 도구가 달라집니다. 사용자가 체감하는 명령 전체 시간은 hyperfine으로 봅니다. hyperfine은 워밍업 실행으로 파일 캐시 영향을 줄이고, 여러 번 반복해 평균과 편차를 보여 주며, 두 명령을 나란히 비교합니다.

```bash
cargo build --release
cp target/release/mytool /tmp/mytool-old
# 코드 수정 후 다시 빌드
cargo build --release
hyperfine --warmup 3 \
  '/tmp/mytool-old search "TODO" big.log' \
  'target/release/mytool search "TODO" big.log'
```

함수 하나의 속도는 criterion(또는 divan) 같은 마이크로벤치마크 크레이트로 잽니다. 벤치마크 파일은 `tests/`와 비슷하게 `benches/` 디렉터리에 두고, Cargo.toml에 `[[bench]]` 항목과 `harness = false`를 적어 기본 벤치마크 하니스 대신 criterion이 실행을 맡게 합니다.

```rust
// benches/matching.rs
// Cargo.toml:
// [dev-dependencies]
// criterion = "x.y" # 버전 확인 필요
// [[bench]]
// name = "matching"
// harness = false
use criterion::{black_box, criterion_group, criterion_main, Criterion};
use mytool::count_matches;

fn bench_count(c: &mut Criterion) {
    let text = "error: disk full\ninfo: ok\n".repeat(10_000);
    c.bench_function("count_matches", |b| {
        b.iter(|| count_matches(black_box(&text), black_box("error")))
    });
}

criterion_group!(benches, bench_count);
criterion_main!(benches);
```

`black_box`는 컴파일러가 결과를 쓰지 않는 계산을 통째로 지워 버리는 일을 막습니다. 이것을 빠뜨리면 실제로는 아무것도 하지 않는 코드를 재게 됩니다.

시간이 어디서 쓰이는지는 cargo flamegraph나 perf로 프로파일링해 찾습니다. 함수 이름이 제대로 보이려면 release 빌드에도 디버그 심볼이 있어야 합니다(설정 방법은 10장 참조). 배포물이 왜 큰지는 cargo-bloat로 확인합니다. 어느 크레이트와 함수가 크기를 차지하는지 보이므로, 크기와 컴파일 시간을 이유로 의존성을 빼야 할지 판단하는 근거가 됩니다. 의존성 수를 보안 측면에서 따지는 일은 12장에서 다룹니다.

### 측정으로 자주 드러나는 개선점

`mytool`처럼 파일을 읽고 패턴을 찾는 도구에서는 대개 다음 항목이 먼저 드러납니다.

- 버퍼링 누락: 버퍼 없는 출력이나 줄마다 잠그는 `println!`이 흔한 병목입니다. 버퍼 입출력의 기본은 4장을 따릅니다.
- 줄마다 새 String 할당: `lines()` 대신 `read_line`에 같은 `String`을 넘기고 매번 `clear()`해 버퍼를 재사용합니다.
- 불필요한 `clone`/`to_string`: 빌려 쓰면 되는 값을 복사하고 있지 않은지 확인합니다.
- UTF-8 검증 비용: 바이트 단위로 검색해도 되는 경우라면 `&str` 대신 `&[u8]`과 `read_until`로 처리합니다.
- 반복 초기화: 루프 안에서 정규식을 매번 컴파일하지 않고 한 번만 만들어 재사용합니다.

CPU 사용량이 한 코어에 몰려 있다면 병렬화도 선택지에 들어가며, 그 방법은 5장에서 다룹니다.

### 시작 시간과 할당자 교체

CLI는 짧게 실행되고 끝나므로 시작 시간이 전체 시간에서 큰 비중을 차지합니다. 설정 파일 로딩, 정규식 컴파일, 비동기 런타임 생성처럼 무거운 초기화는 실제로 필요한 서브커맨드에서만, 필요한 시점에 합니다. `mytool --help`가 설정 파일을 읽느라 늦어진다면 순서가 잘못된 것입니다.

기본 할당자를 mimalloc이나 jemalloc으로 바꾸는 방법도 있지만, 프로파일링 결과 할당이 병목으로 드러난 경우에만 고려합니다. 교체하면 지원 플랫폼이 줄어들거나 바이너리가 커질 수 있으므로, 교체 전후를 hyperfine으로 비교해 효과가 분명할 때만 채택합니다. 성능 회귀를 CI에서 계속 추적하는 운영은 13장에서 이어 갑니다.

### 흔한 실수

- 디버그 빌드로 측정해 release 빌드와 전혀 다른 결론을 냄
- 한 번 실행한 결과만 보고 판단해 캐시나 잡음의 영향을 놓침
- 벤치마크에서 `black_box`를 빼 컴파일러가 측정 대상 코드를 제거함
- 측정 없이 할당자부터 교체함
- 프로파일링 없이 짐작으로 핫스팟을 정하고 엉뚱한 함수를 최적화함

## 12. 보안과 의존성 관리

CLI 도구는 사용자 컴퓨터에서 사용자 권한으로 실행됩니다. 그래서 우리가 끌어온 크레이트 하나하나가 그대로 공격 표면이 됩니다. 명령 주입 방지와 업데이트 서명 검증은 9장에서 다뤘고, 이 장에서는 의존성과 코드, 런타임 입력에 숨어 있는 위험을 다룹니다.

### 의존성을 줄이고 검사를 자동화하기

새 크레이트를 추가하기 전에 표준 라이브러리로 충분한지, 최근까지 유지보수되는지, 전이 의존성을 몇 개나 끌고 오는지 확인합니다. 쓰지 않는 기능은 `default-features = false`로 꺼서 의존성 트리를 줄입니다. 바이너리 크레이트는 `Cargo.lock`을 저장소에 커밋해 빌드를 재현할 수 있게 하고, 사용자에게는 `cargo install --locked mytool`로 설치하도록 안내합니다. `--locked`를 빼면 설치하는 시점의 최신 호환 버전으로 다시 해석되므로, 우리가 검사한 적 없는 조합이 사용자 컴퓨터에서 빌드됩니다.

검사는 사람이 기억해서 돌리지 않고 CI에 맡깁니다. cargo-audit는 RustSec 권고 데이터베이스와 `Cargo.lock`을 대조해 취약한 크레이트를 찾습니다. 새 권고는 코드를 바꾸지 않아도 생기므로, 푸시할 때뿐 아니라 주기적으로도 실행합니다. cargo-deny는 권고 검사에 더해 라이선스, 중복 버전, 출처까지 정책으로 묶습니다.

```toml
# deny.toml
[advisories]
yanked = "deny"

[licenses]
allow = ["MIT", "Apache-2.0"]

[bans]
multiple-versions = "warn"

[sources]
unknown-registry = "deny"
unknown-git = "deny"
```

cargo-vet은 의존성 코드를 누가 검토했는지 기록으로 남기는 도구입니다. 작은 프로젝트라면 새 의존성을 추가하는 PR에서 크레이트의 저장소와 유지보수자를 확인하는 리뷰 관행만으로도 효과가 있습니다.

### unsafe와 비밀 정보

`mytool` 같은 도구는 unsafe가 필요한 경우가 드뭅니다. 크레이트 루트에 `#![forbid(unsafe_code)]`를 두고, 꼭 필요하면 한 모듈에 격리한 다음 `// SAFETY:` 주석으로 불변식을 적습니다. 의존성 트리에서 unsafe를 얼마나 쓰는지는 cargo-geiger로 파악합니다.

토큰을 `--token` 인자로만 받으면 프로세스 목록과 셸 히스토리에 남습니다. 환경 변수나 권한을 제한한 파일, 운영체제 키체인으로 받는 경로를 함께 둡니다. 값을 받은 뒤에는 Debug 출력, 로그, anyhow 오류 맥락에 새지 않도록 감쌉니다. secrecy 같은 래퍼 크레이트를 써도 되고, 아래처럼 직접 만들어도 됩니다.

```rust
use std::fmt;
use std::path::{Path, PathBuf};

pub struct Token(String);

impl fmt::Debug for Token {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("Token(***)")
    }
}

pub fn resolve_in(base: &Path, user: &Path) -> std::io::Result<PathBuf> {
    let base = base.canonicalize()?;
    let full = base.join(user).canonicalize()?;
    if full.starts_with(&base) {
        Ok(full)
    } else {
        Err(std::io::Error::other("기준 디렉터리 밖의 경로입니다"))
    }
}
```

### 경로 조작과 퍼징

사용자가 넘긴 경로에 `..` 구성요소나 절대 경로, 심볼릭 링크가 섞이면 기준 디렉터리 밖의 파일을 읽거나 쓰게 됩니다. 문자열로 `..`를 찾는 검사로는 막지 못하므로, 위 예제처럼 `canonicalize`로 실제 경로를 구한 뒤 기준 디렉터리 접두어를 `Path::starts_with`로 확인합니다. 다만 검사한 뒤 실제로 열기 전에 링크가 바뀌는 경쟁 상태까지 막지는 못한다는 한계가 있습니다.

`mytool`의 패턴 파서처럼 임의 입력을 받는 코드는 cargo-fuzz로 퍼징합니다. cargo-fuzz는 nightly 툴체인이 필요하고, `fuzz_target!` 매크로로 파서 진입점에 무작위 바이트를 넣어 패닉과 경계 오류를 찾습니다. 퍼저가 찾은 입력은 7장의 단위 테스트로 옮겨 회귀 테스트로 고정합니다. 이렇게 만든 감사 도구와 의존성 갱신 흐름을 CI에 엮는 방법은 13장에서 다룹니다.

### 흔한 실수

- 바이너리 크레이트에서 `Cargo.lock`을 커밋하지 않아 빌드가 재현되지 않습니다.
- 토큰을 `--token` 인자로만 받아 셸 히스토리에 남깁니다.
- 비밀 값이 든 구조체에 `#[derive(Debug)]`를 붙여 오류 메시지와 로그에 노출합니다.
- `canonicalize` 없이 문자열 비교로 경로를 검사합니다.
- cargo-audit 경고를 이유를 기록하지 않고 일괄 무시합니다.

## 13. 유지보수와 릴리스 운영

배포한 뒤부터는 사용자의 스크립트와 습관이 `mytool`에 기대기 시작합니다. 이 장에서는 그 기대를 깨뜨리지 않으면서 도구를 고쳐 나가는 규칙과, 반복 작업을 기계에 맡기는 방법을 정리합니다.

### CLI의 공개 API와 SemVer

라이브러리의 공개 API는 함수 시그니처이지만 CLI의 공개 API는 플래그, 서브커맨드, 출력 형식, 종료 코드입니다. 사용자의 셸 스크립트와 CI 설정이 이 네 가지에 기대기 때문입니다. 그러므로 다음 변경은 메이저 버전을 올려야 하는 호환성 파괴입니다.

- 플래그나 서브커맨드의 이름 변경과 삭제
- 기본 동작 변경(예: 대소문자 구분 기본값을 뒤집는 일)
- 기계가 읽는 출력 형식 변경
- 종료 코드의 의미 변경(3장에서 정한 약속)

새 플래그 추가나 사람이 읽는 메시지 문구 수정은 보통 호환 범위로 봅니다. 그래서 사람용 출력은 안정성을 약속하지 않는다고 README에 명시하고, `--json` 출력에만 약속을 겁니다. 필드 추가는 허용하고 삭제, 이름 변경, 타입 변경은 메이저 변경으로 다룹니다. 스크립트 작성자에게는 모르는 필드를 무시하도록 안내합니다. 출력 구조체를 serde로 정의하면 스키마가 코드에 고정되고, 7장의 스냅샷 테스트로 의도하지 않은 변경을 잡을 수 있습니다.

```rust
use clap::Parser;
use serde::Serialize;

#[derive(Serialize)]
pub struct MatchRecord {
    pub path: String,
    pub line: u64,
    pub text: String,
}

#[derive(Parser)]
struct Cli {
    /// 지원 중단: --ignore-case를 쓰십시오
    #[arg(long, hide = true)]
    nocase: bool,
    #[arg(short = 'i', long)]
    ignore_case: bool,
}

fn ignore_case(cli: &Cli) -> bool {
    if cli.nocase {
        eprintln!("경고: --nocase는 다음 메이저 버전에서 제거됩니다. --ignore-case를 쓰십시오.");
    }
    cli.nocase || cli.ignore_case
}
```

### 지원 중단 흐름

플래그를 없앨 때는 바로 지우지 않습니다. 위 예제처럼 옛 플래그를 도움말에서 숨기고, 쓰이면 표준 오류에 경고를 냅니다. 이름만 바뀌고 의미가 같다면 clap의 `alias`로 옛 이름을 새 플래그에 연결하는 편이 더 간단합니다. CHANGELOG에는 제거 예정 버전을 적고, 실제 제거는 다음 메이저 버전에서 합니다. 경고를 표준 출력으로 보내면 파이프 뒤 프로그램이 깨지므로 반드시 표준 오류를 씁니다.

### 릴리스와 품질 검사 자동화

CHANGELOG는 Keep a Changelog 형식으로 관리하고, 커밋 메시지를 Conventional Commits로 맞추면 항목을 자동으로 만들 수 있습니다. release-plz는 릴리스 PR을 열어 버전 올림, CHANGELOG 생성, 태그, crates.io 게시까지 자동화하는 쪽이고, cargo-release는 개발자가 로컬에서 버전 올림, 태그, 게시를 한 명령으로 실행하는 쪽입니다. 혼자 관리하는 도구라면 cargo-release로도 충분하고, 기여자가 많아지면 PR 단위로 검토하는 release-plz가 편합니다. 빌드와 배포 파이프라인은 10장, 보안 감사는 12장을 따릅니다.

MSRV(최소 지원 Rust 버전)는 Cargo.toml의 `rust-version` 필드에 적고, 이를 올리는 일을 마이너 변경으로 볼지 메이저 변경으로 볼지 정책으로 정해 README에 문서화합니다. CI에 MSRV 툴체인으로 빌드하는 작업을 하나 두면 의도치 않게 올라가는 일을 막습니다. 의존성 갱신은 Dependabot이나 Renovate에 맡기되, Cargo.lock 변경 PR이 쏟아지지 않도록 묶음 갱신으로 리뷰 부담을 줄입니다. PR마다 다음 검사를 돌립니다.

```bash
cargo fmt --all -- --check
cargo clippy --all-targets --all-features -- -D warnings
```

이슈 템플릿에는 `mytool --version`, OS, 설치 경로(패키지 관리자인지 직접 다운로드인지), 6장에서 만든 진단 명령의 출력을 필수 항목으로 둡니다. 재현 정보가 처음부터 모이면 되묻는 왕복이 줄어듭니다.

### 흔한 실수

- 사람용 출력을 스크립트가 파싱하도록 방치하다가 문구 수정으로 사용자를 깨뜨림
- 패치 릴리스에서 종료 코드를 슬그머니 바꿈
- 경고 기간 없이 플래그를 제거함
- MSRV를 문서와 CHANGELOG 없이 올림
- clippy 경고를 CI에서 실패로 다루지 않아 경고가 쌓임

## 부록: 확인 필요 항목

- `toml`, `directories` 크레이트의 현재 버전을 crates.io에서 확인해야 합니다.
- clap `ValueEnum` 열거형에 serde `Deserialize`를 함께 derive하는 예제가 그대로 컴파일되는지 확인해야 합니다.
- `std::io::IsTerminal`이 안정화된 Rust 버전을 Rust 릴리스 노트에서 확인(본문에는 버전 미기재)
- tempfile 크레이트 `NamedTempFile::persist`의 오류 타입(`PersistError`의 `error` 필드) 형태를 docs.rs에서 확인
- assert_cmd, predicates, insta의 현재 메이저 버전을 crates.io에서 확인해야 합니다.
- assert_cmd 최신 버전에서 `Command::cargo_bin`이 지원 중단(cargo_bin! 매크로 권장)되었는지 assert_cmd 문서에서 확인해야 합니다.
- assert_cmd 출력을 스냅샷으로 남기는 도우미 크레이트(insta-cmd 등)의 이름과 상태를 crates.io에서 확인해야 합니다.
- CLICOLOR_FORCE 등 NO_COLOR 외 색상 관례 변수의 정확한 의미와 우선순위를 확인해야 합니다(no-color.org, bixense.com/clicolors).
- `std::io::IsTerminal`이 안정화된 Rust 버전을 확인해야 합니다(Rust 릴리스 노트).
- indicatif의 `ProgressDrawTarget::stderr()`가 비터미널에서 자동으로 숨는지, `with_template`/`finish_and_clear`/`suspend` API 이름을 indicatif 문서에서 확인해야 합니다.
- ed25519-dalek의 `VerifyingKey::from_bytes`, `verify_strict`, `Signature::from_bytes` API가 사용하려는 메이저 버전과 맞는지 crate 문서(docs.rs)에서 확인
- `which` 크레이트의 `which::which` 함수 이름과 Windows 확장자(PATHEXT) 처리 범위를 crate 문서에서 확인
- 타임아웃용 크레이트(wait-timeout 등)의 이름과 API를 crates.io에서 확인
- self_update, minisign-verify 등 자체 업데이트·서명 검증 크레이트의 기능 범위를 crate 문서에서 확인
- criterion 크레이트의 현재 버전과 `black_box`를 criterion에서 가져오는지(`std::hint::black_box` 권장 여부)를 crates.io와 criterion 문서에서 확인

