extends RefCounted

const HandoffUrl := preload("res://spikes/desktop_handoff/handoff_url.gd")
const BASE := "http://localhost:8061/connect.html"


func test_builds_all_params() -> bool:
	var u := HandoffUrl.build(BASE, 1000000, 54321, "abc123")
	return u == BASE + "?action=transfer&amount_mist=1000000&network=testnet&port=54321&state=abc123"


func test_encodes_state() -> bool:
	var u := HandoffUrl.build(BASE, 1, 2000, "a b&c=d/e")
	return u.ends_with("state=a%20b%26c%3Dd%2Fe") and not ("a b" in u)


func test_appends_to_existing_query() -> bool:
	return HandoffUrl.build(BASE + "?x=1", 1, 2000, "s").contains(".html?x=1&action=transfer")


func test_rejects_missing_params() -> bool:
	return HandoffUrl.build("", 1, 2000, "s") == "" \
		and HandoffUrl.build(BASE, 0, 2000, "s") == "" \
		and HandoffUrl.build(BASE, 1, 0, "s") == "" \
		and HandoffUrl.build(BASE, 1, 70000, "s") == "" \
		and HandoffUrl.build(BASE, 1, 2000, "") == ""


func test_origin_of() -> bool:
	return HandoffUrl.origin_of(BASE) == "http://localhost:8061" \
		and HandoffUrl.origin_of("https://example.github.io") == "https://example.github.io" \
		and HandoffUrl.origin_of("nonsense") == ""


func test_origin_of_with_path() -> bool:
	return HandoffUrl.origin_of("https://example.github.io/repo/connect.html?x=1#y") \
		== "https://example.github.io"


func test_origin_of_with_query_without_path() -> bool:
	return HandoffUrl.origin_of("https://example.github.io?x=1") == "https://example.github.io" \
		and HandoffUrl.origin_of("https://example.github.io?x=a/b") == "https://example.github.io"


func test_origin_of_with_fragment() -> bool:
	return HandoffUrl.origin_of("https://example.github.io#top") == "https://example.github.io" \
		and HandoffUrl.origin_of("https://example.github.io#a/b?c") == "https://example.github.io"


func test_origin_of_lowercases_scheme_and_host() -> bool:
	return HandoffUrl.origin_of("HTTPS://Example.GitHub.io/Path") == "https://example.github.io"


func test_origin_of_drops_https_default_port() -> bool:
	return HandoffUrl.origin_of("https://example.github.io:443/x") == "https://example.github.io"


func test_origin_of_drops_http_default_port() -> bool:
	return HandoffUrl.origin_of("http://localhost:80/x") == "http://localhost"


func test_origin_of_keeps_other_port() -> bool:
	return HandoffUrl.origin_of("https://example.github.io:8443/x") == "https://example.github.io:8443"


func test_origin_of_keeps_loopback_port() -> bool:
	return HandoffUrl.origin_of("http://localhost:8061/connect.html") == "http://localhost:8061"


func test_origin_of_without_scheme() -> bool:
	return HandoffUrl.origin_of("example.github.io:443/x") == ""


func _parse(url: String) -> String:
	return HandoffUrl.parse_connect_url(PackedStringArray(["--connect-url=" + url]))


func _accepts(urls: Array) -> bool:
	return urls.all(func(u): return _parse(u) == u)


func _rejects(urls: Array) -> bool:
	return urls.all(func(u): return _parse(u) == "")


func test_connect_url_absent() -> bool:
	return HandoffUrl.parse_connect_url(PackedStringArray()) == "" \
		and HandoffUrl.parse_connect_url(PackedStringArray(["--other=1", "--connect-url"])) == ""


func test_connect_url_first_wins() -> bool:
	return HandoffUrl.parse_connect_url(PackedStringArray(["--other=1",
		"--connect-url=https://example.github.io/a", "--connect-url=https://example.github.io/b"])) \
		== "https://example.github.io/a"


func test_connect_url_https() -> bool:
	return _accepts(["https://example.github.io", "https://example.github.io/repo/connect.html"])


func test_connect_url_https_with_port() -> bool:
	return _accepts(["https://example.github.io:8443", "https://example.github.io:8443/connect.html"])


func test_connect_url_http_loopback() -> bool:
	return _accepts(["http://localhost:8061", "http://localhost:8061/connect.html",
		"http://127.0.0.1:8061", "http://127.0.0.1:8061/connect.html"])


func test_connect_url_rejects_other_http() -> bool:
	return _rejects(["http://other.example", "http://other.example:8061/connect.html",
		"http://localhost", "http://127.0.0.1/connect.html", "http://localhost.other.example:8061",
		"http://localhost:8061.other.example"])


func test_connect_url_rejects_other_schemes() -> bool:
	return _rejects(["javascript:alert(1)", "file:///tmp/connect.html", "example.github.io"])


func test_connect_url_rejects_at() -> bool:
	return _rejects(["https://user@example.github.io", "https://example.github.io/a@b",
		"http://localhost:8061@other.example"])


func test_connect_url_rejects_query_fragment_backslash() -> bool:
	return _rejects(["https://example.github.io?x=1", "https://example.github.io/c.html?x=1",
		"https://example.github.io#top", "https://example.github.io\\connect.html"])


func test_connect_url_rejects_whitespace() -> bool:
	return _rejects([" https://example.github.io", "https://example.github.io ",
		"https://example.github.io\n", "https://example.github.io/a b", "https://example.github.io/a\tb"])


func test_connect_url_rejects_path_punctuation() -> bool:
	return _rejects(["https://example.github.io/a\"b", "https://example.github.io/a<b",
		"https://example.github.io/a>b", "https://example.github.io/a|b", "https://example.github.io/a^b",
		"https://example.github.io/a`b", "https://example.github.io/a'b",
		"http://localhost:8061/a\"b"])


func test_connect_url_allowed_path_characters() -> bool:
	return _accepts(["https://example.github.io/Aa0._~%20/+,-"])


func test_connect_url_rejects_port_out_of_range() -> bool:
	return _rejects(["https://example.github.io:99999", "https://example.github.io:65536",
		"https://example.github.io:0", "https://example.github.io:0/connect.html",
		"https://example.github.io:18446744073709551617", "http://localhost:99999", "http://localhost:0",
		"http://127.0.0.1:99999/connect.html", "http://127.0.0.1:0"])


func test_connect_url_accepts_port_in_range() -> bool:
	return _accepts(["https://example.github.io:1", "https://example.github.io:443",
		"https://example.github.io:8061", "https://example.github.io:65535",
		"http://localhost:443", "http://localhost:8061", "http://127.0.0.1:8061/connect.html"])


func test_connect_url_rejects_empty() -> bool:
	return _rejects(["", "https://", "https://:443", "https:///connect.html"])
