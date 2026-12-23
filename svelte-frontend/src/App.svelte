<script lang="ts">
  import { onMount, untrack } from 'svelte'
  import { flip } from 'svelte/animate'
  import { fade } from 'svelte/transition'
  import {
    Search,
    Heart,
    Gamepad2,
    ArrowLeft,
    Maximize,
    RotateCw,
    ArrowDownWideNarrow,
    X,
  } from '@lucide/svelte'
  import { bounce, api, gameOrigin, path, pop, type Game } from './arcade'
  import Banner from './Banner.svelte'
  import GameCard from './GameCard.svelte'
  import Orbit from './Orbit.svelte'
  import { MediaQuery } from 'svelte/reactivity'
  const phone = new MediaQuery('(max-width: 680px)')
  let selected = $state<number>()
  import Studio from './Studio.svelte'

  let route = $state(location.hash)
  let games = $state<Game[]>([]),
    loading = $state(true),
    error = $state(false)
  let query = $state(''),
    order = $state('Newest'),
    saved = $state<number[]>([])
  let favorites = $derived(route === '#favorites')
  let game = $derived(games.find((g) => route === '#game/' + path(g)))
  let visible = $derived.by(() => {
    const term = query.trim().toLowerCase()
    const result = games.filter(
      (g) =>
        (!favorites || saved.includes(g.id)) &&
        [g.title, g.user.user_name, ...g.tags.map((t) => t.name)].some((v) =>
          v.toLowerCase().includes(term),
        ),
    )
    if (order === 'A–Z') result.sort((a, b) => a.title.localeCompare(b.title))
    if (order === 'Oldest') result.reverse()
    return result
  })
  const motion = matchMedia('(prefers-reduced-motion: reduce)')
  let reload = $state(0),
    frame = $state<HTMLIFrameElement>(),
    scroll = 0
  function toggle(id: number) {
    saved = saved.includes(id) ? saved.filter((i) => i !== id) : [...saved, id]
    try {
      localStorage.setItem('asobu.favorites', JSON.stringify(saved))
    } catch {
      /* memory only */
    }
  }
  async function load() {
    // Refresh in the background once there is something to show, so an upload
    // finishing in the studio cannot unmount a game being played.
    loading = !games.length
    error = false
    try {
      const r = await fetch(api + '/games')
      if (!r.ok) throw Error()
      games = (await r.json()).filter((g: Game) => g.status === 'published')
    } catch {
      error = true
    } finally {
      loading = false
    }
  }
  let back = $state('#')
  function navigate() {
    if (location.hash.startsWith('#game/')) {
      back = favorites ? '#favorites' : '#'
      scroll = window.scrollY
    }
    const returning = route.startsWith('#game/')
    route = location.hash
    requestAnimationFrame(() => window.scrollTo(0, returning ? scroll : 0))
  }
  onMount(() => {
    try {
      const ids = JSON.parse(localStorage.getItem('asobu.favorites') || '[]')
      if (Array.isArray(ids)) saved = ids
    } catch {
      /* optional */
    }
    load()
  })
</script>

<svelte:window onhashchange={navigate} />
<svelte:head
  ><title>{game?.title || (favorites ? 'Favorites' : 'Arcade')} · Asobu</title
  ></svelte:head
>
<header>
  <a class="brand" href="#all" onclick={() => (query = '')}
    ><Gamepad2 size={46} strokeWidth={2.5} />Asobu</a
  >
  {#if !route.startsWith('#game/') && route !== '#studio'}
    <label class="input" {@attach pop}
      ><Search size={21} /><input
        aria-label="Search games"
        placeholder="Search games…"
        bind:value={query}
      />
      {#if query}<button
          aria-label="Clear search"
          onclick={() => (query = '')}
          {@attach pop}><X size={18} /></button
        >{/if}
    </label>
  {/if}
  <a
    class={['btn', { active: favorites }]}
    href={favorites ? '#' : '#favorites'}
    onclick={() => (query = '')}
    ><Heart size={20} fill={favorites ? 'currentColor' : 'none'} />Favorites</a
  >
</header>
<main>
  {#if route === '#studio'}
    <Studio refresh={load} />
  {:else if loading}
    <div class="message">
      <span class="loading loading-dots loading-lg"></span> Loading games…
    </div>
  {:else if error && !game}
    <div class="message">
      <h2>Can’t reach the arcade</h2>
      <button class="btn" onclick={load}>Try again</button>
    </div>
  {:else if route.startsWith('#game/')}
    <section {@attach pop}>
      <a href={back} class="btn"><ArrowLeft size={18} /> Back to games</a>
      {#if game}
        <div class="bar">
          <h2>{game.title}</h2>
          <button
            {@attach bounce}
            class="btn btn-circle"
            aria-label="Favorite"
            aria-pressed={saved.includes(game.id)}
            onclick={() => toggle(game.id)}
            ><Heart
              fill={saved.includes(game.id) ? 'currentColor' : 'none'}
            /></button
          >
          {#if gameOrigin && new URL(gameOrigin).origin !== location.origin}
            <button
              {@attach bounce}
              class="btn btn-circle"
              aria-label="Restart game"
              onclick={() => reload++}><RotateCw /></button
            >
            {#if document.fullscreenEnabled}<button
                {@attach bounce}
                class="btn btn-circle"
                aria-label="Fullscreen"
                onclick={() => frame?.requestFullscreen()}><Maximize /></button
              >{/if}
          {/if}
        </div>
        {#if gameOrigin && new URL(gameOrigin).origin !== location.origin}
          {#key reload}<iframe
              {@attach pop}
              bind:this={frame}
              src={`${gameOrigin}/game/${path(game)}/index.html`}
              title={game.title}
              sandbox="allow-scripts allow-pointer-lock allow-same-origin"
              allow="fullscreen; gamepad; autoplay"
            ></iframe>{/key}
        {:else}<p>Configure a separate game origin to enable play.</p>{/if}
        <p>
          By {game.user.user_name}
          {#each game.tags as tag}<span class="badge">{tag.name}</span>{/each}
        </p>
        <p>{game.description || ''}</p>
        {#if game.github_link?.startsWith('https://github.com/')}<a
            class="link"
            href={game.github_link}>View on GitHub</a
          >{/if}
      {:else}<h2>Game not found</h2>{/if}
    </section>
  {:else}
    {#if !favorites}
      <div {@attach pop}>
        <Banner
          disabled={!visible.length}
          random={() =>
            (location.hash =
              'game/' +
              path(visible[Math.floor(Math.random() * visible.length)]))}
        />
      </div>
    {:else}<a class="btn" {@attach pop} href="#all" onclick={() => (query = '')}
        ><ArrowLeft size={18} />All games</a
      >{/if}
    <div class="bar">
      <h2>
        {query ? 'Results' : favorites ? 'Favorites' : 'All games'}
        <span aria-live="polite">{visible.length}</span>
      </h2>
      <label class="sort"
        ><ArrowDownWideNarrow size={18} /><select
          class="select"
          aria-label="Sort games"
          bind:value={order}
          ><option>Newest</option><option>Oldest</option><option>A–Z</option
          ></select
        ></label
      >
    </div>
    {#if phone.current && visible.length}
      <Orbit games={visible} {saved} {toggle} bind:selected />
    {:else}
      <div class="shelf">
        {#each visible as game, i (game.id)}
          <div
            animate:flip={{ duration: motion.matches ? 0 : 235 }}
            out:fade={{ duration: motion.matches ? 0 : 125 }}
          >
            <!-- Untracked: a new index must move the card, not replay this. -->
            <div
              {@attach (node) =>
                pop(node, untrack(() => Math.min(i, 7)) * 0.033)}
            >
              <GameCard
                {game}
                saved={saved.includes(game.id)}
                toggle={() => toggle(game.id)}
              />
            </div>
          </div>
        {:else}
          <div class="message" {@attach pop}>
            {#if query}<h2>No matches</h2>
              <button class="btn" onclick={() => (query = '')}
                >Clear search</button
              >
            {:else if favorites}<Heart size={38} />
              <h2>No favorites yet</h2>
              Tap a heart to save games on this device.
            {:else}<h2>No games yet</h2>
              Check back soon!{/if}
          </div>
        {/each}
      </div>
    {/if}
  {/if}
</main>
