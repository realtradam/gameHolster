import { gsap } from 'gsap'

// Only the cover follows the pointer. The foreground layers part slightly,
// turn toward each other and hold that pose while breathing.
export function tilt(seed: number) {
  // Sample once per game ID, never per hover or frame. Mirror the pose as
  // a pair so both layers always turn inward, whichever side they land on.
  let state = seed | 0
  function range(min: number, max: number) {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0
    return min + (max - min) * (state / 0x100000000)
  }
  range(0, 1) // Mix adjacent IDs before sampling the pose.
  const direction = range(0, 1) < 0.5 ? -1 : 1
  // Positions are fractions of card width; rotations are in degrees.
  const characterPose = {
    x: -direction * range(0.045, 0.095),
    lift: range(0.23, 0.28),
    depth: range(0.09, 0.14),
    pitch: range(-16, -8),
    yaw: direction * range(22, 30),
    roll: direction * range(4, 9),
  }
  const titlePose = {
    x: direction * range(0.035, 0.075),
    lift: range(0.1, 0.14),
    depth: range(0.065, 0.105),
    pitch: range(6, 12),
    yaw: -direction * range(18, 26),
    roll: -direction * range(5, 10),
  }

  return (node: HTMLElement) => {
    const calm = matchMedia('(prefers-reduced-motion: reduce)')
    // How far each layer is out (0-1, overshoots), the side it leans to
    // (-1 left, 1 right), and the pointer on the card (-1 to 1 per axis).
    const s = {
      cover: 0,
      character: 0,
      title: 0,
      heart: 0,
      lean: 0,
      x: 0,
      y: 0,
    }
    const layers = ['cover', 'character', 'title', 'heart'] as const
    let side = seed % 2 ? 1 : -1
    let front: number | undefined
    let hovered = false
    let focused = false
    let active = false
    let started = 0
    let settling: gsap.core.Tween | undefined

    const parts = () => ({
      cover: node.querySelector<HTMLElement>('.cover'),
      character: node.querySelector<HTMLElement>('.character'),
      title: node.querySelector<HTMLElement>('.word, strong'),
      heart: node.querySelector<HTMLElement>('button'),
    })

    function render() {
      const { cover, character, title, heart } = parts()
      const width = node.clientWidth
      const time = gsap.ticker.time - started
      // One circle per breath: pitch and yaw are a quarter cycle apart.
      const phase = (time * 2 * Math.PI) / 4
      const breath = Math.sin(phase)
      const sway = Math.cos(phase)
      const yaw = s.lean * (front === undefined ? 17 : 6) + s.x * 10 + sway * 3
      const pitch = 11 - s.y * 8 + breath * 3
      const roll = s.lean * 4 + sway * 0.7

      if (cover)
        gsap.set(cover, {
          transformPerspective: 900,
          rotationX: pitch * s.cover,
          rotationY: yaw * s.cover,
          rotation: roll * s.cover,
          y: -0.04 * width * s.cover,
        })
      // Keep the artwork and lettering at a stable raster size after the
      // entrance. Only their fractional, composited Y offsets keep changing.
      if (character)
        gsap.set(character, {
          force3D: true,
          transformPerspective: width * 1.65,
          x: characterPose.x * width * s.character,
          z: characterPose.depth * width * s.character,
          rotationX: characterPose.pitch * s.character,
          rotationY: characterPose.yaw * s.character,
          rotation: characterPose.roll * s.character,
          y: -(characterPose.lift + breath * 0.012) * width * s.character,
          scale: 1 + 0.1 * s.character,
        })
      if (title)
        gsap.set(title, {
          force3D: true,
          transformPerspective: width * 1.65,
          x: titlePose.x * width * s.title,
          z: titlePose.depth * width * s.title,
          rotationX: titlePose.pitch * s.title,
          rotationY: titlePose.yaw * s.title,
          rotation: titlePose.roll * s.title,
          y: -(titlePose.lift + breath * 0.006) * width * s.title,
          scale: 1 + 0.05 * s.title,
        })
      if (heart)
        gsap.set(heart, {
          rotation: -(s.lean * 9 + sway * 3) * s.heart,
          y: -0.035 * width * s.heart,
          scale: 1 + 0.1 * s.heart,
        })
      node.style.setProperty('--shadow-x', `${-s.lean * 12 * s.cover}px`)
    }

    function rest() {
      gsap.ticker.remove(render)
      for (const part of Object.values(parts()))
        if (part) gsap.set(part, { clearProps: 'transform' })
      node.style.removeProperty('--shadow-x')
      s.lean = s.x = s.y = 0
    }

    function lean(to: number) {
      side = to
      gsap.to(s, {
        lean: to,
        duration: 0.7,
        ease: 'back.out(2.2)',
        overwrite: 'auto',
      })
    }

    function update() {
      if (front !== undefined) return
      const next = hovered || focused
      if (next === active) return
      active = next
      node.toggleAttribute('data-active', active)
      if (calm.matches) return
      settling?.kill()
      if (active) {
        // Already facing the right way as it pops up from rest.
        if (!s.cover) {
          s.lean = side
          started = gsap.ticker.time
        }
        lean(side)
        gsap.ticker.add(render)
        const out = (
          key: (typeof layers)[number],
          duration: number,
          delay: number,
          ease: string,
        ) => gsap.to(s, { [key]: 1, duration, delay, ease, overwrite: 'auto' })
        out('cover', 0.6, 0, 'back.out(2)')
        out('character', 0.6, 0.04, 'back.out(0.8)')
        out('title', 0.55, 0.09, 'back.out(0.6)')
        out('heart', 0.7, 0.12, 'back.out(3)')
      } else {
        for (const key of layers)
          gsap.to(s, {
            [key]: 0,
            duration: 0.45,
            ease: 'power3.out',
            overwrite: 'auto',
          })
        settling = gsap.delayedCall(0.47, rest)
      }
    }

    function move(event: PointerEvent) {
      if (front !== undefined) return
      const box = node.getBoundingClientRect()
      const at = (value: number, start: number, size: number) =>
        gsap.utils.clamp(-1, 1, ((value - start) / size) * 2 - 1)
      const x = at(event.clientX, box.left, box.width)
      const y = at(event.clientY, box.top, box.height)
      if (event.type === 'pointerenter') side = x < 0 ? -1 : 1
      // Flip over only once the pointer is clearly on the other side.
      else if (active && x * side < -0.3) lean(-side)
      gsap.to(s, { x, y, duration: 0.5, ease: 'power3.out', overwrite: 'auto' })
    }

    const enter = (event: PointerEvent) => {
      hovered = true
      move(event)
      update()
    }
    const leave = () => {
      hovered = false
      update()
    }
    const focus = () => {
      focused = !!node.querySelector(':focus-visible')
      update()
    }
    const blur = (event: FocusEvent) => {
      if (node.contains(event.relatedTarget as Node | null)) return
      focused = false
      update()
    }
    node.addEventListener('pointerenter', enter)
    node.addEventListener('pointermove', move)
    node.addEventListener('pointerleave', leave)
    node.addEventListener('focusin', focus)
    node.addEventListener('focusout', blur)
    function destroy() {
      node.removeEventListener('pointerenter', enter)
      node.removeEventListener('pointermove', move)
      node.removeEventListener('pointerleave', leave)
      node.removeEventListener('focusin', focus)
      node.removeEventListener('focusout', blur)
      active = false
      settling?.kill()
      gsap.killTweensOf(s)
      rest()
    }

    // The carousel already eases its position. Applying another tween here
    // would make the foreground lag behind the finger during a swipe.
    function position(amount: number | undefined) {
      if (amount === undefined) return
      front = amount
      const next = amount > 0
      node.toggleAttribute('data-active', next)
      if (next !== active) {
        active = next
        if (!active || calm.matches) rest()
        else {
          s.lean = side
          gsap.ticker.add(render)
        }
      }
      for (const key of layers) s[key] = amount
      // Match the slot's transform in this paint, even between ticker frames.
      if (active && !calm.matches) render()
    }
    function steer(x: number, y: number) {
      if (!active || calm.matches) return
      gsap.to(s, {
        x,
        y,
        duration: 0.28,
        ease: 'power2.out',
        overwrite: 'auto',
      })
    }
    return { destroy, position, steer }
  }
}
