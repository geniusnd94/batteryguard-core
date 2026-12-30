# BatteryGuard Core

A standalone Swift package extracted from BatteryGuardPro for local battery diagnostics and battery history calculations on macOS 13+ and iOS 16+. Requires Swift 5.9+; no third-party package dependencies.

## What it does

- Parses user-supplied JSON, NDJSON and plist diagnostics into structured battery health metrics.
- Normalizes temperatures and estimates capacity, cycle count and state of health when fields are available.
- Includes a device capacity catalog and heuristic manufacturer decoding. These are estimates and not official Apple verification.
- Stores caller-supplied battery samples at an explicit URL and calculates charging sessions, drain rate, and estimated remaining time.

## Run the tests

From this directory on a compatible Mac with the Swift command-line toolchain (no full Xcode required for the self-test):

```sh
swift run BatteryGuardCoreSelfTest
```

The XCTest suite requires full Xcode (with the XCTest framework available):

```sh
swift test
```

The included tests use inline illustrative diagnostics (not an included device export) and disposable temporary sample history. This is a library, not a finished iOS app or a system-level battery reader. It does not request photo, file-library, or system permissions and excludes the original photo/file cleanup modules. The caller chooses which files to read or use for sample persistence. Calling `BatteryUsageStore.clearAll()` deletes only the caller-specified history file; avoid using an unrelated file path.

## Privacy and limitations

Diagnostic exports may include serial numbers or other sensitive data. Process these locally and do not commit user diagnostics, stored histories or identifiers. The package does not upload diagnostics to a service. Diagnostic field names and meanings can differ by OS version or device; not every available metric is current or reliable. Manufacturer results are heuristic, not proof of authenticity. This independent project is not affiliated with Apple.

## Tiếng Việt

Thư viện Swift xử lý dữ liệu pin người dùng tự cung cấp, hỗ trợ đọc JSON/NDJSON/plist, thống kê tốc độ hao pin và các phiên sạc. Không phải ứng dụng iOS hoàn chỉnh, không có quyền đọc trực tiếp pin từ hệ thống; đã loại bỏ mô-đun xóa ảnh/tệp. Không đưa dữ liệu Analytics thật hoặc số sê-ri thiết bị lên GitHub.
