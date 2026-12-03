defmodule TemplateAppWeb.ForceSSLTest do
  use ExUnit.Case, async: false

  import Plug.Conn
  import Plug.Test

  alias TemplateAppWeb.Endpoint

  setup do
    previous = Application.get_env(:template_app, :force_ssl)

    on_exit(fn ->
      if is_nil(previous) do
        Application.delete_env(:template_app, :force_ssl)
      else
        Application.put_env(:template_app, :force_ssl, previous)
      end
    end)
  end

  test "redirects plain HTTP to HTTPS when enabled" do
    Application.put_env(:template_app, :force_ssl, true)

    conn = request()

    assert conn.status == 301
    assert [location] = get_resp_header(conn, "location")
    assert location == "https://#{Endpoint.host()}/missing"
  end

  test "does not redirect requests the proxy received over HTTPS" do
    Application.put_env(:template_app, :force_ssl, true)

    conn = request([{"x-forwarded-proto", "https"}])

    refute conn.status == 301
  end

  test "does not redirect when disabled" do
    Application.put_env(:template_app, :force_ssl, false)

    refute request().status == 301
  end

  defp request(headers \\ []) do
    conn = conn(:get, "http://www.example.com/missing")
    conn = Enum.reduce(headers, conn, fn {k, v}, acc -> put_req_header(acc, k, v) end)

    # Unknown routes raise after the response is sent, or return a 404 response.
    try do
      Endpoint.call(conn, [])
    rescue
      Phoenix.Router.NoRouteError -> %{conn | status: 404}
    end
  end
end
