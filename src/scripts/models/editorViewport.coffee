class @EditorViewport
	@clampScale: (scale, minimum = 0.25) ->
		numericScale = parseFloat(scale)
		numericScale = 1 if not isFinite(numericScale)
		Math.max(minimum, Math.min(4, numericScale))

	constructor: (options = {}) ->
		@scale = @constructor.clampScale(options.scale ? 1)
		@translateX = options.translateX ? 0
		@translateY = options.translateY ? 0

	clampScale: (scale) -> @constructor.clampScale(scale, @minimum)

	# getBBox is in graph coordinates, independent of the current transform.
	fit: (box, rect) ->
		return unless rect?.width > 0 and rect.height > 0
		if not box?.width or not box.height
			@scale = 1
			@translateX = @translateY = 0
		else
			# Leave room for the zoom controls and arrow heads.
			padding = Math.min(56, rect.width / 4, rect.height / 4)
			@scale = Math.min(4, (rect.width - 2 * padding) / box.width, (rect.height - 2 * padding) / box.height)
			@translateX = rect.width / 2 - (box.x + box.width / 2) * @scale
			@translateY = rect.height / 2 - (box.y + box.height / 2) * @scale
		# Keep wheel, button and pinch zoom continuous even for very large nets.
		@minimum = Math.min(0.25, @scale)
		this

	getTransform: ->
		"translate(#{@translateX},#{@translateY}) scale(#{@scale})"

	getCanvasPoint: (clientX, clientY, rect) ->
		left = rect?.left ? 0
		top = rect?.top ? 0
		{
			x: (clientX - left - @translateX) / @scale
			y: (clientY - top - @translateY) / @scale
		}

	panBy: (deltaX, deltaY) ->
		@translateX += deltaX
		@translateY += deltaY
		this

	zoomAroundClientPoint: (nextScale, clientX, clientY, rect) ->
		clampedScale = @clampScale(nextScale)
		return this if clampedScale is @scale

		anchorPoint = @getCanvasPoint(clientX, clientY, rect)
		left = rect?.left ? 0
		top = rect?.top ? 0
		relativeX = clientX - left
		relativeY = clientY - top

		@translateX = relativeX - anchorPoint.x * clampedScale
		@translateY = relativeY - anchorPoint.y * clampedScale
		@scale = clampedScale
		this
