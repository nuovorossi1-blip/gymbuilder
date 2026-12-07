import { describe, expect, it } from 'vitest'
import { messaggioRisultati } from './ricerca'

describe('ricerca del coach (07/12)', () => {
  it('con Google Modalita AI il coach valuta la risposta e cita i siti, non Google', () => {
    const m = messaggioRisultati('spalla alzate laterali', [
      { titolo: "Google Modalita' AI", url: 'https://www.google.com/search?udm=50', testo: 'Porta le braccia nel piano scapolare...' },
      { titolo: 'fisiopoint.net', url: 'https://fisiopoint.net/dolore-spalla', testo: 'fonte citata da Google' },
    ])
    expect(m).toContain('risposta di Google Modalità AI')
    expect(m).toContain('fisiopoint.net')
  })
  it('senza Google il messaggio resta quello di prima', () => {
    const m = messaggioRisultati('x', [{ titolo: 'a', url: 'https://a.it/x', testo: 't' }])
    expect(m).not.toContain('Google Modalità AI')
    expect(messaggioRisultati('x', [])).toContain('non ha dato risultati')
  })
})
