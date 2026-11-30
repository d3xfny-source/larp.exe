# Cómo jugar LARP.EXE con amigos

Una persona abre el servidor en su PC (el **host**) y las demás se unen con su dirección. No hay servidores centrales (D-001). Todos tienen que tener **la misma versión** del juego: si no, el host no deja entrar y el menú dice qué versión tiene cada uno.

## 1. Bajar y abrir el juego

Cada build viene en un zip: `LARP.EXE-<versión>-linux.zip` o `LARP.EXE-<versión>-windows.zip`. Se descomprime en cualquier carpeta. Es un solo archivo, sin instalar nada.

- **Windows:** doble clic en `LARP.EXE.exe`. Como el juego no está firmado, la primera vez Windows muestra "Windows protegió tu PC": clic en **Más información** y después en **Ejecutar de todas formas**. Si eres el host, cuando el Firewall pregunte, permite el acceso en **redes privadas**.
- **Linux (también Bazzite o SteamOS):** el archivo `LARP.EXE.x86_64` tiene que poder ejecutarse. En el explorador de archivos: clic derecho, Propiedades, Permisos, y marcar "Permitir ejecutar como programa". O en una terminal: `chmod +x LARP.EXE.x86_64` y después `./LARP.EXE.x86_64`.

En el menú principal, escribe tu nombre en **Nombre**.

## 2. El host abre el servidor

En **Crear servidor**, elige el **Modo** y el **Mapa** (gg_azotea o gg_india, que es más chico y va bien para duelos), deja el puerto en `7777` y pulsa **Crear servidor**. El juego usa **UDP**.

Si son pocos, en **Bots** elige "Rellenar hasta N": el servidor se completa con bots hasta N jugadores. Cada vez que entra alguien sale un bot, y cuando alguien se va vuelve uno. El nivel de los bots (noob, normal, pro o al azar) se elige en **Jugador > Bots**, el mismo que para practicar. Con "Al azar" cada bot sale con uno y su nombre lo dice.

Si el juego va lento en algún PC, en **Opciones > Gráficos** elige calidad **Baja**, o baja la **Resolución 3D**.

| Modo | Jugadores | Cómo se gana |
| --- | --- | --- |
| Gun Game FFA | 2 a 8 | Cada baja sube tu arma; gana quien mata con la última. |
| 1v1 | 2 | Duelo de Gun Game al mejor de 3 rondas: gana quien gana dos. |
| Red vs Blue | 4, 6 u 8 | Rojo contra azul, cada equipo con un set de armas al azar. Gana el primero en llegar a la meta de bajas (20 en un 2 contra 2). No hay fuego amigo. |

Ahora los demás necesitan una dirección para llegar a tu PC. Hay tres casos:

| Caso | Qué hacer |
| --- | --- |
| Todos en la misma casa (misma red) | La dirección es la IP local del host, por ejemplo `192.168.1.20`. En Windows sale con `ipconfig`; en Linux con `ip addr`. |
| Por internet, el host puede abrir puertos en su router | Abrir el puerto UDP 7777 hacia el PC del host y pasar la IP pública. |
| Por internet sin poder abrir puertos (**Starlink**, internet móvil, CGNAT) | Usar **playit.gg** o **Tailscale** (abajo). |

Con Starlink no se pueden abrir puertos, así que Connie usa una de estas dos opciones.

### Opción A: playit.gg (solo lo instala el host)

1. El host crea una cuenta gratis en [playit.gg](https://playit.gg) y descarga el programa (el "agent") para su sistema. En Linux viene como un archivo que se ejecuta igual que el juego.
2. Abre el agent y lo vincula con su cuenta siguiendo el enlace que muestra.
3. En la página de playit.gg crea un **túnel UDP** que apunte al puerto local **7777**.
4. playit.gg le da una dirección del estilo `algo.gl.at.ply.gg:12345`. Esa es la que se pasa a los amigos (con el número del final).
5. El agent tiene que quedar abierto mientras se juega.

Los amigos no instalan nada: escriben esa dirección en **Unirse a un servidor**.

### Opción B: Tailscale (lo instalan todos)

1. Cada jugador instala [Tailscale](https://tailscale.com/download) y entra con su cuenta.
2. El host invita a los demás a su red de Tailscale (compartir su máquina o invitar usuarios desde el panel de Tailscale).
3. La dirección del host es su IP de Tailscale, que empieza con `100.` (se ve en la app de Tailscale).

Con Tailscale el ping suele ser un poco mejor, porque la conexión va directa cuando se puede.

## 3. Los demás se unen

En **Unirse a un servidor**, escribe la dirección que te pasó el host y pulsa **Unirse**. Sin número de puerto se usa el 7777.

Ejemplos que funcionan: `192.168.1.20`, `100.101.102.103`, `algo.gl.at.ply.gg:12345`.

## 4. Durante la partida

- **F3** (o el panel táctil del mando): el host empieza o termina el Gun Game.
- **Tab**: lista de jugadores con su ping, nivel y bajas.
- **Y**: chat.
- Quien entra con la partida empezada se suma en el nivel 1 (en Red vs Blue, al equipo con menos jugadores).
- Si el host cierra el juego o se le corta internet, todos vuelven al menú con un aviso. Se vuelve a crear el servidor y listo.

## Mando DualSense en Linux

En Linux el panel táctil del DualSense también funciona como touchpad de notebook y mueve el ratón (en pantalla dividida, la mira del jugador 1). El juego ya no dispara al apretarlo, pero para que deje de mover el ratón:

- **Escritorio KDE (Bazzite, SteamOS en modo escritorio):** Preferencias del sistema, Touchpad, elegir "DualSense Wireless Controller Touchpad" y desmarcar "Activado" (o "Desactivar touchpad").
- **Con Steam abierto:** agregar LARP.EXE a Steam como "juego que no es de Steam" y abrirlo desde ahí; en la configuración del mando del juego, poner el panel táctil sin función (o desactivar Steam Input para el juego).

## Si algo falla

| Qué dice el menú | Qué revisar |
| --- | --- |
| "Se agotó el tiempo de espera" | La dirección, que el host haya pulsado Crear servidor y que el agent de playit.gg (o Tailscale) esté abierto. En Windows, que el Firewall deje pasar al juego. |
| "El servidor tiene la versión X y tú la Y" | Bajar la misma build que el host. |
| "Se perdió la conexión con el servidor" | El host se cayó o se cortó su internet. |
| "El host cerró el servidor" | El host salió al menú o cerró el juego. |
