# swift-http-structured-headers

Building this package gives a work under the AGPL 3.0 (`LICENSE`) or under rule.codes' commercial licence, sold at https://rule.codes.

A fork of `apple/swift-http-structured-headers`. Not affiliated with `apple`.

The API of Apple's [swift-http-structured-headers](https://github.com/apple/swift-http-structured-headers) 1.7.1, over rule.codes' [ietf-rfc-9651](https://github.com/rule-codes/ietf-rfc-9651).

Code that is written against Apple's library builds against this one when its manifest changes the lines below. The modules are still `StructuredFieldValues` and `RawStructuredFieldValues`, and Apple's own tests pass against it.

| Apple's name | What gives it here |
|---|---|
| `StructuredFieldValueParser` | Apple's order of parsing and Apple's errors. Each key and each bare item is read by ietf-rfc-9651, except a byte sequence: Apple gives its base64 text and does not decode it |
| `StructuredFieldValueSerializer` | Apple's order of writing. Each key and each bare item is checked and written by ietf-rfc-9651, except a byte sequence, whose text is written as it is, and an empty key, which Apple does not refuse |
| `PseudoDecimal` | Apple's mantissa and exponent, so 1.0 and 1.00 differ. Its text and its `Double` come from ietf-rfc-9651. Making one from a `Double` is Apple's rounding |
| `structuredHeadersIsValidToken` | the token of ietf-rfc-9651 |
| `RFC9651BareItem`, `Item`, `InnerList`, `BareInnerList`, `ItemOrInnerList`, `StructuredHeaderError` | Apple's types |
| `OrderedMap` | Apple's code: a list of entries, which keeps a key that a literal names twice |
| `StructuredFieldValues`: the encoder and the decoder for `Codable` | Apple's code, over Foundation |

```swift
// Apple's package
.package(url: "https://github.com/apple/swift-http-structured-headers.git", from: "1.7.1")
.product(name: "StructuredFieldValues", package: "swift-http-structured-headers")

// This fork
.package(url: "https://github.com/rule-forks/swift-http-structured-headers", branch: "main")
.product(name: "StructuredFieldValues", package: "swift-http-structured-headers")
```

On Apple platforms the manifest also declares at least version 27 for each platform it builds for, because this package does:

```swift
platforms: [.macOS("27.0"), .iOS("27.0")]
```

SwiftPM names a package by the last part of its URL, which is the same here as for Apple's, so only the `.package` line changes and each `package:` name stays. Where another dependency still takes Apple's package, the root package also sets a mirror, with Apple's URL exactly as that dependency writes it, `.git` included:

```sh
swift package config set-mirror --original https://github.com/apple/swift-http-structured-headers.git --mirror https://github.com/rule-forks/swift-http-structured-headers
```

A dependency that names a version of the upstream then takes this fork's `main` as well, because the root package names that branch. A scratch package on Linux with Swift 6.4.4 that also takes Apple's swift-nio-extras 1.35.6 proved these lines on 25 December 2026: with the mirror it builds. Without the mirror the two addresses are one package identity, and `swift build` had not finished after 20 minutes.

On Apple platforms a mirror helps only where the package that takes the original declares version 27 too: SwiftPM refuses a package that depends on one with a higher minimum version than its own. Most libraries declare a lower one, and such a library needs a fork of its own before it can stand beside this one there. Linux has no such limit.

Name the branch `main`: there are no version tags until rule.codes' packages have theirs. It builds with Swift 6.4 for Linux and for macOS, iOS, tvOS, watchOS and visionOS 27.

The fork's own tests, in `Fork Tests`, cover what Apple's tests do not reach: the error for each kind of malformed value, byte sequences that are not base64, the digits of a decimal, and maps with a key named twice. They pass against Apple's 1.7.1 too.

`sh-parser` is Apple's command that prints a field it reads from standard input.

No rule.codes package depends on this one.

## What differs from swift-http-structured-headers 1.7.1

`rule codes fork input` gives both packages the same header values and the same values to write, made from a seed by `Tests/Same Input`, and finds this difference and no other:

- input `a parser read again after it refused`: a second call on a `StructuredFieldValueParser` that has thrown starts at another byte here, so it can give another value or error. Apple's parser moves on byte by byte as it reads; ietf-rfc-9651 moves only past a value it has read whole. The first call, and each call after a successful one, give the same.

## License

This package's own code is under AGPL 3.0 only, in `LICENSE`. rule.codes sells a commercial licence for it at https://rule.codes. The names, tests, documentation catalogues, `sh-parser` and the code marked above as Apple's are Apple's and the SwiftNIO project authors', under the Apache 2.0 licence in `LICENSE-APACHE`, with their contributors in `CONTRIBUTORS.txt`. Each file that comes from the upstream keeps its header, and a changed one says so.
