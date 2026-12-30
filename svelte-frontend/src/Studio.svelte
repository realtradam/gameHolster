<script lang="ts">
  import { onDestroy, onMount } from 'svelte'
  import { api, pop } from './arcade'
  let { refresh }: { refresh: () => Promise<void> } = $props()
  let name = $state(''),
    admin = $state(false),
    busy = $state(true),
    message = $state(takeLoginError())
  let open = true
  onDestroy(() => (open = false))
  onMount(() => {
    fetch(api + '/auth/data', { credentials: 'include' })
      .then(async (r) => {
        if (r.ok) {
          const user = await r.json()
          name = user?.user_name || ''
          admin = user?.admin === true
        } else if (r.status !== 401) addMessage('Session check failed.')
      })
      .catch(() => addMessage('Cannot reach the API.'))
      .finally(() => (busy = false))
  })
  function takeLoginError() {
    const address = new URL(location.href)
    const error = address.searchParams.get('login_error')
    if (error === null) return ''
    address.searchParams.delete('login_error')
    history.replaceState(history.state, '', address)
    return error === 'closed'
      ? 'Only the owner can sign in for now.'
      : "Sign-in didn't work. Try again."
  }
  function addMessage(text: string) {
    message = message ? `${message} ${text}` : text
  }
  function refusalReasons(body: unknown) {
    if (!body || typeof body !== 'object' || Array.isArray(body)) return ''
    const sentences: string[] = []
    for (const [field, reasons] of Object.entries(body)) {
      if (!Array.isArray(reasons)) return ''
      const label = field.charAt(0).toUpperCase() + field.slice(1)
      for (const reason of reasons) {
        if (typeof reason !== 'string') return ''
        sentences.push(`${label.replaceAll('_', ' ')} ${reason}.`)
      }
    }
    return sentences.join(' ')
  }
  async function publish(e: SubmitEvent & { currentTarget: HTMLFormElement }) {
    e.preventDefault()
    const data = new FormData(e.currentTarget)
    busy = true
    message = ''
    try {
      let response = await fetch(api + '/upload_token', {
        method: 'POST',
        credentials: 'include',
      })
      if (response.ok) {
        const { token, url } = await response.json()
        try {
          response = await fetch(url, {
            method: 'POST',
            headers: { Authorization: `Bearer ${token}` },
            credentials: 'omit',
            body: data,
          })
        } catch {
          message =
            "Can't reach the upload address. Turn on Tailscale, and allow local network access if the browser asks."
          return
        }
      }
      if (response.status === 401) {
        name = ''
        message = 'Sign in again.'
        return
      }
      if (!response.ok) {
        const reasons =
          response.status === 422 &&
          refusalReasons(await response.json().catch(() => null))
        message =
          reasons ||
          `Upload failed (${response.status}). Check the files and try again.`
        return
      }
      await refresh()
      // The player may have moved on, or reopened the studio, meanwhile.
      if (open && location.hash === '#studio') location.hash = ''
    } catch {
      message = 'Connection lost. Check the arcade before retrying.'
    } finally {
      busy = false
    }
  }
  async function logout() {
    try {
      const r = await fetch(api + '/auth/logout', {
        method: 'DELETE',
        credentials: 'include',
      })
      if (r.status !== 204) throw Error()
      name = ''
      message = ''
    } catch {
      message = 'Sign out failed.'
    }
  }
</script>

<section {@attach pop}>
  <h2>Game studio</h2>
  {#if name}
    <div>
      {name} ·
      <button class="link" disabled={busy} onclick={logout}>Sign out</button>
    </div>
  {/if}
  {#if name && admin}
    <form onsubmit={publish} {@attach pop}>
      <label>Title<input required class="input" name="game[title]" /></label>
      <label
        >Description<textarea class="textarea" name="game[description]"
        ></textarea></label
      >
      <label
        >GitHub link<input
          type="url"
          class="input"
          name="game[github_link]"
        /></label
      >
      <label
        >Game ZIP · index.html at the root<input
          required
          class="file-input"
          type="file"
          accept=".zip"
          name="game[zip]"
        /></label
      >
      {#each [['card', 'Cover (5:7)'], ['title', 'Title image'], ['char', 'Character']] as [key, title]}
        <label
          >{title}<input
            required
            class="file-input"
            type="file"
            accept="image/*"
            name={'game[' + key + '_img]'}
          /></label
        >
      {/each}
      <label
        >Artwork<select class="select" name="game[img_rendering]"
          ><option value="auto">Smooth</option><option value="pixelated"
            >Pixel art</option
          ></select
        ></label
      >
      <input type="hidden" name="game[status]" value="1" />
      <button class="btn primary" disabled={busy}
        >{busy ? 'Uploading…' : 'Publish game'}</button
      >
    </form>
  {:else if busy}<span class="loading"></span>
  {:else if !name}<form method="post" action={api + '/auth/github'}>
      <button class="btn primary">Sign in with GitHub</button>
    </form>{/if}
  {#if message}<p role="alert">{message}</p>{/if}
</section>

<style>
  section {
    max-width: 530px;
    margin: auto;
    background: white;
    border-radius: 30px;
    padding: 5%;
  }
  section,
  form,
  label {
    display: grid;
    gap: 16px;
  }
  label {
    gap: 6px;
  }
  form :is(input, textarea, select) {
    width: 100%;
  }
</style>
