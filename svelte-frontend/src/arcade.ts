/// <reference types="vite/client" />
import { gsap } from 'gsap'
export type Game = {
  id: number
  title: string
  titleSlug: string
  description: string | null
  github_link: string | null
  img_rendering: 'pixelated' | 'auto' | 'crisp-edges' | null
  status: string
  tags: { name: string }[]
  user: { user_name: string }
}
const env = import.meta.env
export const api =
  (env.VITE_API_ORIGIN || (env.DEV ? 'http://localhost:3000' : '')) + '/api/v1'
export const gameOrigin =
  env.VITE_GAME_ORIGIN || (env.DEV ? 'http://127.0.0.1:3000' : '')
export const client = env.VITE_GITHUB_CLIENT_ID
export const path = (g: Game) =>
  encodeURIComponent(g.user.user_name) + '/' + encodeURIComponent(g.titleSlug)
export function bounce(node: HTMLElement) {
  const play = () => {
    if (matchMedia('(prefers-reduced-motion: reduce)').matches) return
    const icon = node.querySelector('svg')
    if (icon)
      gsap.fromTo(
        icon,
        { scale: 0.7, rotation: -14 },
        {
          scale: 1,
          rotation: 0,
          duration: 0.38,
          ease: 'back.out(3)',
          overwrite: true,
          clearProps: 'transform',
        },
      )
  }
  node.addEventListener('click', play)
  return () => node.removeEventListener('click', play)
}
export function pop(node: HTMLElement, delay = 0) {
  if (matchMedia('(prefers-reduced-motion: reduce)').matches) return
  const tween = gsap.from(node, {
    opacity: 0,
    y: 9,
    scale: 0.974,
    duration: 0.24,
    delay,
    ease: 'power2.out',
    clearProps: 'transform,opacity',
  })
  return () => {
    tween.kill()
  }
}
