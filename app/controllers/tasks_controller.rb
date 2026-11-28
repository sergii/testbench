class TasksController < ApplicationController
  def new
    @company = current_organization.companies.find(params[:company_id])
    @task = @company.tasks.build(due_on: Date.current)
  end

  def create
    @company = current_organization.companies.find(params[:company_id])
    @task = @company.tasks.build(params.require(:task).permit(:title, :due_on, :priority))
    if @task.save
      redirect_to @company, status: :see_other, notice: "Task created."
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    task = current_organization.tasks.find(params[:id])
    return head :unprocessable_content unless params.dig(:task, :status) == "completed"

    TaskCompletion.new(task: task, membership: current_membership).call
    redirect_to task.company, status: :see_other, notice: "Task completed."
  end
end
