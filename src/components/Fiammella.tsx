/** Fiammella arancione SVG per le calorie (come sull'orologio, Grafica.kt). */
export function Fiammella({ className = 'h-6 w-5' }: { className?: string }) {
  return (
    <svg viewBox="0 0 24 30" className={className} fill="none" aria-hidden>
      <path
        d="M13 1C20.2 8.1 23.3 16.5 20.9 23.4C19 28.2 15.6 29.4 12 29.4C7.2 29.4 3.4 26.1 2.4 21C1.4 15.9 4.1 10.8 7 7.8C6.5 11.4 7.7 13.5 8.6 12.6C8.9 7.5 10.6 3.3 13 1Z"
        fill="#FF9F1C"
      />
      <path
        d="M12.5 13.2C16.1 16.8 17 21.6 15.4 24.9C14.4 27 13.2 27.6 12 27.6C9.6 27.6 8.2 24.9 8.4 21.6C8.6 18 10.6 15.3 12.5 13.2Z"
        fill="#FFD166"
        fillOpacity="0.88"
      />
    </svg>
  )
}
