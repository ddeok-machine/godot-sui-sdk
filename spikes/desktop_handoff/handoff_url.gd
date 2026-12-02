extends RefCounted
## Builds the connect-page URL. Throwaway spike code.


## Returns "" if any required value is missing or out of range.
static func build(base_url: String, amount_mist: int, port: int, state: String) -> String:
	if base_url == "" or amount_mist <= 0 or port < 1024 or port > 65535 or state == "":
		return ""
	var query := "action=%s&amount_mist=%d&network=%s&port=%d&state=%s" % [
		"transfer".uri_encode(), amount_mist, "testnet".uri_encode(), port, state.uri_encode()]
	return base_url + ("&" if "?" in base_url else "?") + query


## "http://localhost:8061/connect.html" -> "http://localhost:8061"
## Matches the browser's Origin header for ASCII hosts: lowercase scheme and host, no default port.
static func origin_of(url: String) -> String:
	var scheme_end := url.find("://")
	if scheme_end < 0:
		return ""
	var end := url.length()
	for delimiter in ["/", "?", "#"]:
		var at := url.find(delimiter, scheme_end + 3)
		if at >= 0:
			end = mini(end, at)
	var origin := url.substr(0, end).to_lower()
	if origin.begins_with("https://"):
		return origin.trim_suffix(":443")
	if origin.begins_with("http://"):
		return origin.trim_suffix(":80")
	return origin


## Value of the first "--connect-url=<url>" argument, or "" if absent or not acceptable.
## Accepts https://host[:port] and http://localhost:port or http://127.0.0.1:port, each with an
## optional path. A port must be 1-65535. The path is limited to [A-Za-z0-9._~%/+,-].
static func parse_connect_url(args: PackedStringArray) -> String:
	const PREFIX := "--connect-url="
	# \z, not $: $ would also match before a trailing newline.
	const PATTERN := "^(https://[A-Za-z0-9.-]+(:[0-9]+)?|http://(localhost|127\\.0\\.0\\.1):[0-9]+)" \
		+ "(/[A-Za-z0-9._~%/+,-]*)?\\z"
	for arg in args:
		if arg.begins_with(PREFIX):
			var url := arg.substr(PREFIX.length())
			var found := RegEx.create_from_string(PATTERN).search(url)
			if found == null:
				return ""
			# Group 1 is "scheme://host[:port]", so the third ":" slice is the port or "".
			var port_text := found.get_string(1).get_slice(":", 2)
			return url if port_text == "" or _port_in_range(port_text) else ""
	return ""


static func _port_in_range(digits: String) -> bool:
	# The length check keeps to_int() from overflowing on very long input.
	var significant := digits.lstrip("0")
	return significant.length() <= 5 and significant.to_int() >= 1 and significant.to_int() <= 65535
