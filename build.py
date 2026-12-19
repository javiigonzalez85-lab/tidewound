# Builds the installable copy of the game from the Tidewound source page.
import sys
src = open(sys.argv[1]).read()
head = ('<link rel="manifest" href="manifest.webmanifest">\n<meta name="theme-color" content="#0a3039">\n'
        '<meta name="mobile-web-app-capable" content="yes">\n<link rel="icon" href="icons/icon-192.png">\n'
        '<link rel="apple-touch-icon" href="icons/apple-180.png">\n')
src = src.replace('<title>Tidewound</title>', '<title>Tidewound</title>\n' + head, 1)
reg = ("<script>if('serviceWorker' in navigator&&location.protocol==='https:'){addEventListener('load',()=>{"
       "navigator.serviceWorker.register('./sw.js').catch(()=>{})})}</script>\n")
i = src.rindex('</body>')
src = src[:i] + reg + src[i:]
open('index.html', 'w').write(src)
