-- Apply before variants copy the fluid box.
return function(box)
  for _, connection in ipairs(box.pipe_connections) do
    connection.hide_connection_info = true
  end
  return box
end
