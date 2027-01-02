# Export the rendered geometry without the editor's pan, zoom or Angular bindings.
class SvgExport extends Service
	constructor: ($window, $timeout) ->
		svgNS = 'http://www.w3.org/2000/svg'
		xlinkNS = 'http://www.w3.org/1999/xlink'

		copyElement = (source, parent) ->
			return if source.matches('.dragline, .initState')
			element = document.createElementNS(svgNS, source.localName)
			parent.appendChild(element)
			for name in ['id', 'd', 'transform', 'r', 'x', 'y', 'dy', 'width', 'height', 'startOffset', 'marker-start', 'marker-end']
				element.setAttribute(name, source.getAttribute(name)) if source.hasAttribute(name)

			if source.matches('.edge')
				element.setAttribute('fill', 'none')
				element.setAttribute('stroke', 'black')
				element.setAttribute('stroke-width', 4)
				element.setAttribute('marker-end', 'url(#endArrow)') if source.matches('.self-edge')
			else if source.matches('.edge-label-path')
				element.setAttribute('fill', 'none')
			else if source.matches('.node')
				element.setAttribute('fill', 'white')
				element.setAttribute('stroke', 'black')
				element.setAttribute('stroke-width', 1.5)
			else if source.localName is 'textPath'
				ref = source.getAttributeNS(xlinkNS, 'href') or source.getAttribute('xlink:href')
				element.setAttributeNS(xlinkNS, 'xlink:href', ref)

			if source.children.length
				copyElement(child, element) for child in source.children
			else if source.localName in ['text', 'textPath']
				element.textContent = source.textContent
			return

		@serialize = (name, canvas) ->
			graph = canvas.querySelector('.viewport')
			box = graph.getBBox()
			margin = 16
			width = Math.ceil(box.width) + 2 * margin
			height = Math.ceil(box.height) + 2 * margin
			svg = document.createElementNS(svgNS, 'svg')
			svg.setAttribute('viewBox', "#{box.x - margin} #{box.y - margin} #{width} #{height}")
			svg.setAttribute('width', width)
			svg.setAttribute('height', height)
			svg.setAttribute('font-family', 'sans-serif')
			svg.setAttribute('font-size', 12)
			svg.setAttribute('font-weight', 'bold')
			svg.setAttribute('text-anchor', 'middle')
			title = document.createElementNS(svgNS, 'title')
			title.textContent = name
			svg.appendChild(title)
			svg.appendChild(canvas.querySelector('defs').cloneNode(true))
			copyElement(child, svg) for child in graph.children
			new XMLSerializer().serializeToString(svg)

		@download = (name, canvas) =>
			blob = new Blob([@serialize(name, canvas)], {type: 'image/svg+xml;charset=utf-8'})
			url = $window.URL.createObjectURL(blob)
			link = document.createElement('a')
			link.href = url
			link.download = name + '.svg'
			document.body.appendChild(link)
			try
				link.click()
			finally
				link.remove()
				$timeout((-> $window.URL.revokeObjectURL(url)), 1000, false)
