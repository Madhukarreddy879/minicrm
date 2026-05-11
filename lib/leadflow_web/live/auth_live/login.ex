defmodule LeadFlowWeb.AuthLive.Login do
  use LeadFlowWeb, :live_view

  def mount(_params, _session, socket) do
    {:ok, assign(socket, form: to_form(%{"email" => "", "password" => ""}, as: :user))}
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={%{user: @current_user}}>
      <div class="mx-auto flex min-h-[70vh] max-w-6xl items-center justify-center px-4 py-10">
        <div class="grid w-full overflow-hidden rounded-3xl border border-slate-200 bg-white shadow-2xl shadow-slate-200/80 lg:grid-cols-[1.05fr_0.95fr]">
          <section class="hidden bg-slate-950 p-10 text-white lg:block">
            <div class="flex items-center gap-3">
              <div class="grid size-12 place-items-center rounded-2xl bg-emerald-400 font-black text-slate-950">
                LF
              </div>
              <div>
                <p class="text-xl font-bold">LeadFlow</p>
                <p class="text-sm text-white/50">Multi-tenant sales operations</p>
              </div>
            </div>
            <div class="mt-24 max-w-md">
              <p class="text-4xl font-bold tracking-tight">
                Run every sales floor from one polished command center.
              </p>
              <p class="mt-5 text-sm leading-6 text-white/60">
                Users, teams, caller availability, assignment audit trails, and Android API access start here.
              </p>
            </div>
          </section>

          <section class="p-6 sm:p-10">
            <div class="mx-auto max-w-md">
              <p class="text-sm font-semibold uppercase tracking-[0.2em] text-emerald-600">
                Welcome back
              </p>
              <h1 class="mt-3 text-3xl font-bold tracking-tight text-slate-950">
                Sign in to LeadFlow
              </h1>

              <.form
                for={@form}
                id="login-form"
                action={~p"/log_in"}
                method="post"
                class="mt-8 space-y-5"
              >
                <.input field={@form[:email]} type="email" label="Email" required />
                <.input field={@form[:password]} type="password" label="Password" required />
                <label class="flex items-center gap-3 text-sm text-slate-600">
                  <input
                    type="checkbox"
                    name="user[remember_me]"
                    value="true"
                    class="rounded border-slate-300 text-emerald-600"
                  /> Keep me signed in
                </label>
                <button
                  id="login-submit"
                  class="w-full rounded-xl bg-slate-950 px-5 py-3 text-sm font-bold text-white shadow-lg shadow-slate-300 transition hover:-translate-y-0.5 hover:bg-emerald-600"
                  type="submit"
                >
                  Sign in
                </button>
              </.form>
            </div>
          </section>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
