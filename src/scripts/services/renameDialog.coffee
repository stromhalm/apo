###
	This service shows the dialog to rename a net.
###

class RenameDialog extends Service
	constructor: (formDialogService, netStorageService, $state) ->

		@open = (oldName, event) ->
			formDialogService.runDialog({
				title: "Rename Net"
				text: "Enter a new name for the net."
				event: event
				formElements: [{
					type: "text"
					name: "New Name"
					value: oldName
					validation: (name) -> netStorageService.validateName(name, oldName)
				}]
			})
			.then (formElements) ->
				if formElements
					newName = formElements[0].value
					netStorageService.renameNet(oldName, newName)
					$state.go "editor", name: newName
