# Changelog

El changelog se divide por series de versión. Cada serie tiene su propio archivo en [`changelog/`](changelog/).

| Serie | Etapa | Archivo | Estado |
| --- | --- | --- | --- |
| 0.1.x | Prototipo (fases 1 a 5 del roadmap) | [changelog/0.1-prototipo.md](changelog/0.1-prototipo.md) | En curso |

**Regla:** cada PR agrega su entrada arriba de todo en el archivo de la serie de su versión. Por ejemplo, `[0.1.4]` va en `changelog/0.1-prototipo.md`. La comprobación automática busca el archivo `docs/changelog/X.Y-*.md` que corresponde a la versión del título.

Cuando el prototipo termine y se decida la siguiente etapa, se abre una serie nueva con su propio archivo (por ejemplo `changelog/0.2-nombre.md`).
