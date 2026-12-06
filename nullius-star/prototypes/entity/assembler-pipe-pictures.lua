local pictures = require("__base__/prototypes/entity/assembler-pictures").assembler2pipepictures

return function()
  return table.deepcopy(pictures)
end
