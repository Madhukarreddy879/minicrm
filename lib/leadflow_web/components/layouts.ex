defmodule LeadFlowWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use LeadFlowWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm/phoenix/scopes.html)"

  slot :inner_block, required: true

  def app(assigns) do
    assigns = assign(assigns, :current_user, current_user(assigns[:current_scope]))

    ~H"""
    <%= if @current_user do %>
      <div class="min-h-screen bg-[#f5f6f3] text-slate-950">
        <div class="flex min-h-screen">
          <aside class="hidden w-72 shrink-0 border-r border-white/10 bg-slate-950 text-white lg:flex lg:flex-col">
            <.brand />
            <nav class="flex-1 space-y-1 px-4 py-5 text-sm font-semibold">
              <.nav_link href={~p"/dashboard"} icon="hero-squares-2x2" label="Dashboard" />
              <.nav_link href={~p"/users"} icon="hero-users" label="Users" />
              <.nav_link href={~p"/teams"} icon="hero-user-group" label="Teams" />
              <.nav_link href={~p"/pipelines"} icon="hero-rectangle-stack" label="Pipelines" />
              <.nav_link href={~p"/leads"} icon="hero-queue-list" label="Leads" />
              <.nav_link href={~p"/leads/import"} icon="hero-arrow-up-tray" label="Import leads" />
              <.nav_link
                href={~p"/settings/custom-fields"}
                icon="hero-code-bracket-square"
                label="Custom fields"
              />
              <.nav_link href={~p"/settings/sources"} icon="hero-megaphone" label="Sources" />
              <.nav_link
                href={~p"/assignment-rules"}
                icon="hero-adjustments-horizontal"
                label="Assignment"
              />
              <.nav_link href="#" icon="hero-chart-bar-square" label="Analytics" />
            </nav>
          </aside>

          <section class="min-w-0 flex-1">
            <header class="sticky top-0 z-20 border-b border-slate-200/80 bg-white/85 backdrop-blur-xl">
              <div class="flex h-16 items-center justify-between gap-4 px-4 sm:px-6 lg:px-8">
                <div>
                  <p class="text-xs font-bold uppercase tracking-[0.18em] text-slate-400">
                    Organization
                  </p>
                  <p class="text-sm font-bold text-slate-900">{@current_user.organization.name}</p>
                </div>
                <div class="flex items-center gap-3">
                  <span class="hidden rounded-full bg-emerald-50 px-3 py-1 text-xs font-bold capitalize text-emerald-700 sm:inline">
                    {@current_user.role}
                  </span>
                  <.link
                    href={~p"/log_out"}
                    method="delete"
                    class="rounded-xl border border-slate-200 bg-white px-3 py-2 text-sm font-bold text-slate-700 transition hover:border-rose-200 hover:text-rose-600"
                  >
                    Log out
                  </.link>
                </div>
              </div>
            </header>
            <main class="px-4 py-8 sm:px-6 lg:px-8">
              <div class="mx-auto max-w-7xl">{render_slot(@inner_block)}</div>
            </main>
          </section>
        </div>
      </div>
    <% else %>
      <main class="min-h-screen bg-[#f5f6f3]">{render_slot(@inner_block)}</main>
    <% end %>

    <.flash_group flash={@flash} />
    """
  end

  attr :href, :string, required: true
  attr :icon, :string, required: true
  attr :label, :string, required: true

  def nav_link(assigns) do
    ~H"""
    <.link
      href={@href}
      class="flex items-center gap-3 rounded-xl px-3 py-2.5 text-white/70 transition hover:bg-white/10 hover:text-white"
    >
      <.icon name={@icon} class="size-5" />{@label}
    </.link>
    """
  end

  def brand(assigns) do
    ~H"""
    <div class="flex h-20 items-center gap-3 border-b border-white/10 px-6">
      <div class="grid size-11 place-items-center rounded-2xl bg-emerald-400 text-lg font-black text-slate-950">
        LF
      </div>
      <div>
        <p class="text-lg font-bold leading-5">LeadFlow</p>
        <p class="mt-1 text-xs font-medium text-white/50">Sales operations</p>
      </div>
    </div>
    """
  end

  defp current_user(%{user: user}), do: user
  defp current_user(_), do: nil

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={show(".phx-client-error #client-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={show(".phx-server-error #server-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  @doc """
  Provides dark vs light theme toggle based on themes defined in app.css.

  See <head> in root.html.heex which applies the theme before page load.
  """
  def theme_toggle(assigns) do
    ~H"""
    <div class="relative flex flex-row items-center rounded-full border border-slate-200 bg-slate-100">
      <div class="absolute left-0 h-full w-1/3 rounded-full border border-slate-200 bg-white transition-[left] [[data-theme=light]_&]:left-1/3 [[data-theme=dark]_&]:left-2/3" />

      <button
        class="z-10 flex w-1/3 cursor-pointer p-2"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="system"
      >
        <.icon name="hero-computer-desktop-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="z-10 flex w-1/3 cursor-pointer p-2"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="light"
      >
        <.icon name="hero-sun-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="z-10 flex w-1/3 cursor-pointer p-2"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="dark"
      >
        <.icon name="hero-moon-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>
    </div>
    """
  end
end
